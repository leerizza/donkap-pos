import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/product/domain/low_stock_alert.dart';
import 'package:flutter_test/flutter_test.dart';

Product p(String id, int stock, {bool track = true}) => Product(
    id: id,
    name: id,
    barcode: id,
    price: 1000,
    stock: stock,
    trackStock: track);

void main() {
  test('menghitung produk menipis yang stoknya dilacak', () {
    final alert = LowStockAlert();
    expect(alert.count([p('a', 5), p('b', 6), p('c', 0, track: false)]), 1);
    expect(alert.count([p('b', 6)]), 0);
  });

  test('setelah ditutup tetap hilang walau stok produk yang sama turun', () {
    final alert = LowStockAlert()..dismiss([p('a', 5), p('b', 20)]);
    expect(alert.count([p('a', 3), p('b', 20)]), 0);
  });

  test('muncul lagi saat ada produk lain yang menipis', () {
    final alert = LowStockAlert()..dismiss([p('a', 5), p('b', 20)]);
    expect(alert.count([p('a', 5), p('b', 4)]), 2);
  });

  test('muncul lagi saat produk yang sudah diisi menipis lagi', () {
    final alert = LowStockAlert()..dismiss([p('a', 2)]);
    expect(alert.count([p('a', 30)]), 0);
    expect(alert.count([p('a', 4)]), 1);
  });
}
