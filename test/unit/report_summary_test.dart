import 'package:billing_app/features/debt/domain/entities/debt.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction_item.dart';
import 'package:billing_app/features/transaction/domain/report_summary.dart';
import 'package:flutter_test/flutter_test.dart';

final day = DateTime(2026, 12, 10);

Transaction sale(String id, double total, PaymentMethod m,
        {DateTime? at, double cost = 0, DateTime? voidedAt}) =>
    Transaction(
      id: id,
      invoiceNumber: id,
      createdAt: at ?? day.add(const Duration(hours: 10)),
      paymentMethod: m,
      totalAmount: total,
      voidedAt: voidedAt,
      items: [
        TransactionItem(
            productId: 'p',
            productName: 'P',
            price: total,
            quantity: 1,
            total: total,
            costPrice: cost),
      ],
    );

ReportSummary compute(List<Transaction> txs,
        {List<Debt> debts = const [], double expenses = 0}) =>
    ReportSummary.compute(
      transactions: txs,
      debts: debts,
      expenses: expenses,
      start: day,
      end: day.add(const Duration(days: 1)),
    );

void main() {
  test('kasbon sale is revenue but not cash; repayment is cash, not sales', () {
    final s = compute([
      sale('a', 10000, PaymentMethod.cash, cost: 8000),
      sale('b', 20000, PaymentMethod.kasbon, cost: 15000),
    ], debts: [
      Debt(
        id: 'd',
        customerName: 'Ani',
        amount: 50000,
        createdAt: day.subtract(const Duration(days: 5)),
        payments: [
          DebtPayment(
              id: 'x', amount: 5000, paidAt: day.add(const Duration(hours: 9))),
          DebtPayment(
              id: 'y',
              amount: 7000,
              paidAt: day.subtract(const Duration(days: 1))),
        ],
      ),
    ]);
    expect(s.sales, 30000);
    expect(s.kasbonSales, 20000);
    expect(s.paidSales, 10000);
    expect(s.kasbonRepayments, 5000);
    expect(s.cashIn, 15000);
    expect(s.kasbonOutstanding, 38000);
    expect(s.grossProfit, 7000);
  });

  test('voided sales and cancelled kasbon are excluded', () {
    final s = compute([
      sale('a', 10000, PaymentMethod.qris, cost: 1),
      sale('v', 99000, PaymentMethod.cash, cost: 1, voidedAt: day),
    ], debts: [
      Debt(
        id: 'd',
        customerName: 'Ani',
        amount: 20000,
        createdAt: day,
        cancelledAt: day,
        payments: [
          DebtPayment(id: 'x', amount: 5000, paidAt: day),
        ],
      ),
    ]);
    expect(s.sales, 10000);
    expect(s.transactionCount, 1);
    expect(s.cashIn, 10000);
    expect(s.kasbonOutstanding, 0);
  });

  test('operating profit subtracts expenses; unknown cost marks estimate', () {
    final s = compute([
      sale('a', 10000, PaymentMethod.cash, cost: 6000),
      sale('b', 5000, PaymentMethod.transfer),
    ], expenses: 12000);
    expect(s.grossProfit, 4000 + 5000);
    expect(s.operatingProfit, -3000);
    expect(s.isEstimate, isTrue);
    expect(s.salesWithUnknownCost, 1);
  });

  test('sales outside the period are ignored', () {
    final s = compute([
      sale('old', 10000, PaymentMethod.cash,
          at: day.subtract(const Duration(minutes: 1))),
      sale('next', 10000, PaymentMethod.cash,
          at: day.add(const Duration(days: 1))),
    ]);
    expect(s.isEmpty, isTrue);
  });
}
