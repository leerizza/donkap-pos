import 'package:billing_app/features/cash/domain/cash_session.dart';
import 'package:billing_app/features/debt/domain/entities/debt.dart';
import 'package:billing_app/features/expense/domain/entities/expense.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

final open = DateTime(2026, 12, 10, 8);
final end = DateTime(2026, 12, 10, 21);
DateTime at(int h) => DateTime(2026, 12, 10, h);

Transaction tx(String id, double total, PaymentMethod m,
        {DateTime? created, DateTime? voidedAt, double refund = 0}) =>
    Transaction(
      id: id,
      invoiceNumber: id,
      createdAt: created ?? at(10),
      items: const [],
      totalAmount: total,
      paymentMethod: m,
      voidedAt: voidedAt,
      refundAmount: refund,
    );

CashSummary compute(
  List<Transaction> txs, {
  List<Debt> debts = const [],
  List<Expense> expenses = const [],
  List<CashEntry> entries = const [],
}) =>
    CashSummary.compute(
      session: CashSession(
          id: 's', openedAt: open, openingBalance: 200000, entries: entries),
      end: end,
      transactions: txs,
      debts: debts,
      expenses: expenses,
    );

void main() {
  test('hanya uang tunai yang masuk laci', () {
    final s = compute([
      tx('a', 50000, PaymentMethod.cash),
      tx('b', 30000, PaymentMethod.qris),
      tx('c', 20000, PaymentMethod.transfer),
      tx('d', 40000, PaymentMethod.kasbon),
      tx('old', 99000, PaymentMethod.cash, created: at(7)),
    ]);
    expect(s.cashSales, 50000);
    expect(s.nonCashSales, 50000);
    expect(s.expected, 250000);
  });

  test('jual tunai lalu batal di shift yang sama: bersih 0', () {
    final s = compute([
      tx('a', 50000, PaymentMethod.cash, voidedAt: at(11), refund: 50000),
    ]);
    expect(s.expected, 200000);
  });

  test('batal jual dari shift sebelumnya mengurangi laci', () {
    final s = compute([
      tx('a', 50000, PaymentMethod.cash,
          created: at(7), voidedAt: at(11), refund: 50000),
      tx('q', 30000, PaymentMethod.qris,
          created: at(7), voidedAt: at(11), refund: 30000),
    ]);
    expect(s.refunds, 50000);
    expect(s.expected, 150000);
  });

  test('cicilan kasbon, kas masuk/keluar, pengeluaran dari laci', () {
    final s = compute(
      [],
      debts: [
        Debt(
            id: 'd',
            customerName: 'Ani',
            amount: 100000,
            createdAt: at(1),
            payments: [
              DebtPayment(id: 'p1', amount: 25000, paidAt: at(12)),
              DebtPayment(id: 'p0', amount: 9000, paidAt: at(7)),
            ]),
      ],
      expenses: [
        Expense(
            id: 'e1',
            category: 'Lainnya',
            amount: 15000,
            date: at(13),
            cashSessionId: 's'),
        Expense(id: 'e2', category: 'Sewa', amount: 500000, date: at(13)),
      ],
      entries: [
        CashEntry(id: 'i', isIn: true, amount: 50000, at: at(9)),
        CashEntry(id: 'o', isIn: false, amount: 100000, at: at(18)),
      ],
    );
    expect(s.kasbonPayments, 25000);
    expect(s.cashExpenses, 15000);
    // 200.000 + 25.000 + 50.000 − 100.000 − 15.000
    expect(s.expected, 160000);
  });

  test('ringkasan tersimpan bisa dibaca ulang sama persis', () {
    final s = compute([tx('a', 50000, PaymentMethod.cash)]);
    expect(CashSummary.fromMap(s.toMap()), s);
  });
}
