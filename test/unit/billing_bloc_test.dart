import 'package:billing_app/core/error/failure.dart';
import 'package:billing_app/features/billing/presentation/bloc/billing_bloc.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/product/domain/repositories/product_repository.dart';
import 'package:billing_app/features/product/domain/usecases/product_usecases.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

class _FakeRepo implements ProductRepository {
  @override
  Future<Either<Failure, Product>> getProductByBarcode(String barcode) async =>
      Left(CacheFailure('not found'));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _sabun = Product(
    id: 's',
    name: 'Sabun',
    barcode: '2',
    price: 5000,
    stock: 12,
    wholesaleMinQty: 6,
    wholesalePrice: 4500,
    packName: 'Pak',
    packSize: 6);

class _SabunRepo implements ProductRepository {
  @override
  Future<Either<Failure, Product>> getProductByBarcode(String barcode) async =>
      barcode == _sabun.barcode
          ? const Right(_sabun)
          : const Left(CacheFailure('not found'));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

BillingBloc _scanBloc() => BillingBloc(
    getProductByBarcodeUseCase: GetProductByBarcodeUseCase(_SabunRepo()));

BillingBloc _bloc() => BillingBloc(
    getProductByBarcodeUseCase: GetProductByBarcodeUseCase(_FakeRepo()));

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('tambah satu pak langsung pakai harga grosir', () async {
    final bloc = _bloc()..add(const AddProductToCartEvent(_sabun, quantity: 6));
    await _settle();
    expect(bloc.state.itemCount, 6);
    expect(bloc.state.subtotal, 6 * 4500);
    await bloc.close();
  });

  test('tidak boleh melebihi stok', () async {
    final bloc = _bloc()
      ..add(const AddProductToCartEvent(_sabun, quantity: 6))
      ..add(const AddProductToCartEvent(_sabun, quantity: 6))
      ..add(const AddProductToCartEvent(_sabun));
    await _settle();
    expect(bloc.state.itemCount, 12);
    await bloc.close();
  });

  test('diskon persen & nominal tidak melebihi subtotal', () async {
    final bloc = _bloc()..add(const AddProductToCartEvent(_sabun, quantity: 2));
    await _settle();
    bloc.add(const ApplyDiscountEvent(10, DiscountType.percent));
    await _settle();
    expect(bloc.state.discountAmount, 1000);
    expect(bloc.state.totalAmount, 9000);

    bloc.add(const ApplyDiscountEvent(50000, DiscountType.nominal));
    await _settle();
    expect(bloc.state.totalAmount, 0);
    await bloc.close();
  });

  test('produk dihitung dengan stok 0: pesan "sudah habis"', () async {
    final bloc = _bloc();
    final errors = <String>[];
    final sub = bloc.stream.listen((s) {
      if (s.error != null) errors.add(s.error!);
    });
    bloc.add(AddProductToCartEvent(_sabun.copyWith(stock: 0)));
    await _settle();
    expect(errors, ['Sabun sudah habis.']);
    expect(bloc.state.cartItems, isEmpty);
    await sub.cancel();
    await bloc.close();
  });

  test('produk tanpa hitung stok boleh melebihi angka stok', () async {
    final bloc = _bloc()
      ..add(AddProductToCartEvent(_sabun.copyWith(stock: 0, trackStock: false),
          quantity: 30));
    await _settle();
    expect(bloc.state.itemCount, 30);
    await bloc.close();
  });

  test('diskon persen dibulatkan ke rupiah penuh', () async {
    const p =
        Product(id: 'k', name: 'Kopi', barcode: '', price: 3333, stock: 9);
    final bloc = _bloc()..add(const AddProductToCartEvent(p));
    await _settle();
    bloc.add(const ApplyDiscountEvent(10, DiscountType.percent));
    await _settle();
    expect(bloc.state.discountAmount, 333);
    expect(bloc.state.totalAmount, 3000);
    await bloc.close();
  });

  test('keranjang ikut harga terbaru setelah produk diubah', () async {
    final bloc = _bloc()..add(const AddProductToCartEvent(_sabun, quantity: 2));
    await _settle();
    expect(bloc.state.subtotal, 10000);
    bloc.add(SyncCartProductsEvent([_sabun.copyWith(price: 6000, stock: 3)]));
    await _settle();
    expect(bloc.state.subtotal, 12000);
    expect(bloc.state.cartItems.single.quantity, 2);
    expect(bloc.state.cartItems.single.product.stock, 3);
    await bloc.close();
  });

  test('produk yang dihapus keluar dari keranjang dengan pesan', () async {
    final bloc = _bloc()..add(const AddProductToCartEvent(_sabun));
    await _settle();
    final errors = <String>[];
    final sub = bloc.stream.listen((s) {
      if (s.error != null) errors.add(s.error!);
    });
    bloc.add(const SyncCartProductsEvent([]));
    await _settle();
    expect(bloc.state.cartItems, isEmpty);
    expect(errors.single, contains('Sabun'));
    await sub.cancel();
    await bloc.close();
  });

  group('bunyi beep saat scan', () {
    test('scan yang berhasil masuk keranjang menambah hitungan', () async {
      final bloc = _scanBloc()..add(const ScanBarcodeEvent('2'));
      await _settle();
      await _settle();
      expect(bloc.state.itemCount, 1);
      expect(bloc.state.scanAdded, 1);
      bloc.add(const ScanBarcodeEvent('2'));
      await _settle();
      await _settle();
      expect(bloc.state.scanAdded, 2);
      await bloc.close();
    });

    test('barcode tidak dikenal tidak berbunyi', () async {
      final bloc = _scanBloc()..add(const ScanBarcodeEvent('999'));
      await _settle();
      await _settle();
      expect(bloc.state.scanAdded, 0);
      await bloc.close();
    });

    test('stok tidak cukup tidak berbunyi', () async {
      final bloc = _scanBloc()
        ..add(const AddProductToCartEvent(_sabun, quantity: 12))
        ..add(const ScanBarcodeEvent('2'));
      await _settle();
      await _settle();
      expect(bloc.state.itemCount, 12);
      expect(bloc.state.scanAdded, 0);
      await bloc.close();
    });

    test('tambah manual tidak berbunyi, kosongkan keranjang tidak mereset',
        () async {
      final bloc = _scanBloc()
        ..add(const AddProductToCartEvent(_sabun))
        ..add(const ScanBarcodeEvent('2'));
      await _settle();
      await _settle();
      expect(bloc.state.scanAdded, 1);
      bloc.add(ClearCartEvent());
      await _settle();
      expect(bloc.state.cartItems, isEmpty);
      expect(bloc.state.scanAdded, 1);
      await bloc.close();
    });
  });

  group('produk timbangan di keranjang', () {
    const telur = Product(
        id: 't',
        name: 'Telur',
        barcode: '9',
        price: 28000,
        stock: 1000,
        soldByWeight: true);

    test('¼ kg + ½ kg jadi satu baris 0,75 kg, dihitung 1 barang', () async {
      final bloc = _bloc()
        ..add(const AddProductToCartEvent(telur, quantity: 250))
        ..add(const AddProductToCartEvent(telur, quantity: 500))
        ..add(const AddProductToCartEvent(_sabun, quantity: 2));
      await _settle();
      expect(bloc.state.cartItems.first.quantity, 750);
      expect(bloc.state.subtotal, 21000 + 10000);
      expect(bloc.state.itemCount, 3);
      await bloc.close();
    });

    test('melebihi stok gram ditolak', () async {
      final bloc = _bloc()
        ..add(const AddProductToCartEvent(telur, quantity: 750))
        ..add(const AddProductToCartEvent(telur, quantity: 500));
      await _settle();
      expect(bloc.state.cartItems.single.quantity, 750);
      await bloc.close();
    });

    test('ubah cara jual saat di keranjang: barisnya dikeluarkan', () async {
      final bloc = _bloc()
        ..add(const AddProductToCartEvent(telur, quantity: 250));
      await _settle();
      bloc.add(SyncCartProductsEvent([telur.copyWith(soldByWeight: false)]));
      await _settle();
      expect(bloc.state.cartItems, isEmpty);
      await bloc.close();
    });
  });
}
