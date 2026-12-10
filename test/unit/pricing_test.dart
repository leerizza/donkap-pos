import 'package:billing_app/features/billing/domain/entities/cart_item.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:flutter_test/flutter_test.dart';

const _indomie = Product(
  id: 'p1',
  name: 'Indomie',
  barcode: '1',
  price: 3500,
  stock: 100,
  costPrice: 2800,
  wholesaleMinQty: 10,
  wholesalePrice: 3200,
  packName: 'Dus',
  packSize: 40,
);

void main() {
  group('Harga grosir', () {
    test('harga normal di bawah minimal beli', () {
      expect(_indomie.unitPriceFor(9), 3500);
      final item = CartItem(product: _indomie, quantity: 9);
      expect(item.isWholesale, isFalse);
      expect(item.total, 9 * 3500);
    });

    test('harga grosir tepat di minimal beli dan di atasnya', () {
      expect(_indomie.unitPriceFor(10), 3200);
      final item = CartItem(product: _indomie, quantity: 40);
      expect(item.isWholesale, isTrue);
      expect(item.total, 40 * 3200);
    });

    test('tanpa grosir bila harga atau minimal tidak diisi', () {
      const p = Product(id: 'x', name: 'x', barcode: '', price: 1000);
      expect(p.hasWholesale, isFalse);
      expect(p.unitPriceFor(1000), 1000);
      expect(p.copyWith(wholesaleMinQty: 1, wholesalePrice: 900).hasWholesale,
          isFalse, reason: 'min 1 bukan grosir');
    });
  });

  group('Satuan besar', () {
    test('hasPack butuh nama dan isi > 1', () {
      expect(_indomie.hasPack, isTrue);
      expect(_indomie.copyWith(packSize: 1).hasPack, isFalse);
      expect(_indomie.copyWith(packName: '').hasPack, isFalse);
    });
  });

  test('copyWith mempertahankan harga modal & grosir', () {
    final p = _indomie.copyWith(stock: 3);
    expect(p.stock, 3);
    expect(p.costPrice, 2800);
    expect(p.wholesalePrice, 3200);
    expect(p.packSize, 40);
  });
}
