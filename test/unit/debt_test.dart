import 'package:billing_app/features/debt/domain/entities/debt.dart';
import 'package:flutter_test/flutter_test.dart';

Debt _debt(String id, double amount, DateTime at, {String name = 'Bu Ani'}) =>
    Debt(id: id, customerName: name, amount: amount, createdAt: at);

void main() {
  final d1 = _debt('1', 50000, DateTime(2026, 1, 1));
  final d2 = _debt('2', 30000, DateTime(2026, 1, 5));
  final other = _debt('3', 10000, DateTime(2026, 1, 2), name: 'Pak Budi');
  var n = 0;
  String id() => 'pay${n++}';

  test('bayar sebagian melunasi kasbon terlama dulu', () {
    final updated = CustomerDebt.allocatePayment([d2, d1, other],
        customerName: 'bu ani ', amount: 60000,
        paidAt: DateTime(2026, 2, 1), newId: id);
    expect(updated.map((d) => d.id), ['1', '2']);
    expect(updated[0].isPaid, isTrue);
    expect(updated[1].remaining, 20000);
  });

  test('bayar lebih dari utang tidak membuat sisa minus', () {
    final updated = CustomerDebt.allocatePayment([d1],
        customerName: 'Bu Ani', amount: 999999,
        paidAt: DateTime(2026, 2, 1), newId: id);
    expect(updated.single.paid, 50000);
    expect(updated.single.remaining, 0);
  });

  test('kasbon lunas dilewati', () {
    final lunas = d1.copyWith(payments: [
      DebtPayment(id: 'x', amount: 50000, paidAt: DateTime(2026, 1, 2)),
    ]);
    final updated = CustomerDebt.allocatePayment([lunas, d2],
        customerName: 'Bu Ani', amount: 10000,
        paidAt: DateTime(2026, 2, 1), newId: id);
    expect(updated.map((d) => d.id), ['2']);
  });

  test('dikelompokkan per pelanggan tanpa peduli huruf besar/kecil', () {
    final groups = CustomerDebt.group(
        [d1, d2, other, _debt('4', 5000, DateTime(2026, 1, 9), name: 'BU ANI')]);
    expect(groups.length, 2);
    final ani = groups.firstWhere((g) => g.name.toLowerCase() == 'bu ani');
    expect(ani.remaining, 85000);
  });

  test('kasbon batal tidak dihitung sebagai sudah dibayar', () {
    final cancelled = Debt(
        id: '4',
        customerName: 'Bu Ani',
        amount: 50000,
        createdAt: DateTime(2026, 1, 3),
        cancelledAt: DateTime(2026, 1, 4));
    final c = CustomerDebt('Bu Ani', [cancelled, d2]);
    expect(c.total, 30000);
    expect(c.remaining, 30000);
    expect(c.total - c.remaining, 0);
    expect(CustomerDebt('Bu Ani', [cancelled]).total, 0);
  });
}
