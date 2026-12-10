import 'package:billing_app/features/transaction/domain/entities/transaction.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction_item.dart';
import 'package:flutter_test/flutter_test.dart';

Transaction _tx({List<TransactionItem>? items, double discount = 0}) {
  final list = items ??
      const [
        TransactionItem(
            productId: 'a', productName: 'A', price: 5000, quantity: 2,
            total: 10000, costPrice: 3000),
        TransactionItem(
            productId: 'b', productName: 'B', price: 2000, quantity: 1,
            total: 2000, costPrice: 1500),
      ];
  final subtotal = list.fold(0.0, (s, i) => s + i.total);
  return Transaction(
    id: '1',
    invoiceNumber: 'INV-1',
    createdAt: DateTime(2026, 1, 1),
    items: list,
    totalAmount: subtotal - discount,
    discountAmount: discount,
    paymentMethod: PaymentMethod.cash,
    cashReceived: 20000,
  );
}

void main() {
  test('laba kotor = total setelah diskon - modal', () {
    final t = _tx(discount: 1000);
    expect(t.subtotal, 12000);
    expect(t.totalCost, 7500);
    expect(t.profit, 11000 - 7500);
    expect(t.change, 9000);
    expect(t.hasUnknownCost, isFalse);
  });

  test('modal kosong ditandai', () {
    final t = _tx(items: const [
      TransactionItem(
          productId: 'a', productName: 'A', price: 1000, quantity: 1,
          total: 1000),
    ]);
    expect(t.hasUnknownCost, isTrue);
    expect(t.profit, 1000);
  });

  test('batal transaksi hanya menandai, data lain utuh', () {
    final t = _tx().copyWith(
        voidedAt: DateTime(2026, 1, 2), voidReason: 'Salah input');
    expect(t.isVoided, isTrue);
    expect(t.voidReason, 'Salah input');
    expect(t.totalAmount, 12000);
    expect(_tx().isVoided, isFalse);
  });

  test('nama metode bayar lama tetap terbaca', () {
    expect(PaymentMethodLabel.fromName('kasbon'), PaymentMethod.kasbon);
    expect(PaymentMethodLabel.fromName(null), PaymentMethod.qris);
  });
}
