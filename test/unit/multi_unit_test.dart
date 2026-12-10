import 'package:billing_app/features/billing/domain/entities/cart_item.dart';
import 'package:billing_app/features/product/data/models/product_model.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:flutter_test/flutter_test.dart';

const mie = Product(
  id: 'mie',
  name: 'Mie',
  barcode: '111',
  price: 3000,
  unit: 'bungkus',
  extraUnits: [
    ProductUnit(name: 'Renteng', size: 10, barcode: '222', price: 28000),
    ProductUnit(name: 'Dus', size: 40, barcode: '333', price: 100000),
  ],
);

void main() {
  test('scan barcode satuan menambah isi satuan; stok tetap satuan dasar', () {
    expect(mie.quantityForBarcode('111'), 1);
    expect(mie.quantityForBarcode('222'), 10);
    expect(mie.quantityForBarcode('333'), 40);
    expect(mie.quantityForBarcode('999'), isNull);
    expect(mie.allBarcodes, ['111', '222', '333']);
  });

  test('total baris: satuan terbesar dulu, sisa harga satuan dasar', () {
    expect(mie.lineTotal(3), 9000);
    expect(mie.lineTotal(10), 28000);
    // 1 dus + 1 renteng + 5 bungkus
    expect(mie.lineTotal(55), 100000 + 28000 + 15000);
    expect(const CartItem(product: mie, quantity: 55).total, 143000);
    expect(const CartItem(product: mie, quantity: 55).isWholesale, isTrue);
  });

  test('harga satuan yang lebih mahal tidak dipakai', () {
    const p = Product(
        id: 'x',
        name: 'X',
        barcode: '',
        price: 1000,
        extraUnits: [ProductUnit(name: 'Pak', size: 10, price: 12000)]);
    expect(p.lineTotal(10), 10000);
  });

  test('produk lama dengan packName tetap punya satuan', () {
    const old = Product(
        id: 'o', name: 'O', barcode: '', price: 1000, packName: 'Dus', packSize: 24);
    expect(old.units.single.name, 'Dus');
    expect(old.units.single.size, 24);
    expect(old.lineTotal(24), 24000);
    expect(old.unitLabel, 'pcs');
  });

  test('model menyimpan satuan dan copyWith tidak menghilangkannya', () {
    final m = ProductModel.fromEntity(mie.copyWith(stock: 5));
    expect(m.unit, 'bungkus');
    expect(m.extraUnits, mie.extraUnits);
    expect(m.copyWith(price: 3500).extraUnits, hasLength(2));
  });
}
