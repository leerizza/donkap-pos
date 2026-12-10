import 'package:billing_app/features/inventory/domain/restock.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction_item.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 31);

Product p(String id, int stock,
        {bool track = true, String pack = '', int size = 0}) =>
    Product(
        id: id,
        name: id,
        barcode: id,
        price: 1000,
        stock: stock,
        trackStock: track,
        packName: pack,
        packSize: size);

Transaction sale(String pid, int qty, DateTime at, {bool voided = false}) =>
    Transaction(
      id: '$pid$at',
      invoiceNumber: 'x',
      createdAt: at,
      totalAmount: qty * 1000,
      paymentMethod: PaymentMethod.cash,
      voidedAt: voided ? at : null,
      items: [
        TransactionItem(
            productId: pid,
            productName: pid,
            price: 1000,
            quantity: qty,
            total: qty * 1000.0)
      ],
    );

void main() {
  test('saran beli = rata-rata/hari × 21 − stok, dibulatkan ke pak', () {
    final a = RestockAdvice.compute(
      [p('mie', 10, pack: 'Dus', size: 40), p('gula', 3)],
      [
        sale('mie', 60, DateTime(2026, 12, 20)),
        sale('mie', 99, DateTime(2026, 11, 1)), // di luar 30 hari
        sale('mie', 50, DateTime(2026, 12, 21), voided: true),
      ],
      now,
    );
    // mie: 60/30 = 2/hari → cukup 5 hari (< 7) → 2×21−10 = 32 → 1 dus = 40
    final mie = a.toBuy.firstWhere((l) => l.product.id == 'mie');
    expect(mie.sold, 60);
    expect(mie.daysLeft, 5);
    expect(mie.suggested, 40);
    // gula: stok ≤ 5 tapi tidak pernah terjual → tanpa angka saran
    final gula = a.toBuy.firstWhere((l) => l.product.id == 'gula');
    expect(gula.suggested, 0);
    expect(a.slowMovers.map((l) => l.product.id), ['gula']);
    expect(a.bestSellers.map((l) => l.product.id), ['mie']);
  });

  test('stok cukup dan produk tanpa hitung stok tidak disarankan', () {
    final a = RestockAdvice.compute(
      [p('beras', 100), p('es', 0, track: false)],
      [
        sale('beras', 30, DateTime(2026, 12, 20)),
        sale('es', 30, DateTime(2026, 12, 20)),
      ],
      now,
    );
    expect(a.toBuy, isEmpty);
    expect(a.slowMovers, isEmpty);
    expect(a.bestSellers, hasLength(2));
  });
}
