import '../../debt/domain/entities/debt.dart';
import 'entities/transaction.dart';

/// Figures for the Laporan tab over one period.
///
/// Sales (revenue) and cash received are kept apart:
/// - a kasbon sale is revenue now but cash only when the customer pays;
/// - a kasbon repayment is cash in, never a new sale;
/// - barang masuk (purchases) is stock, not an expense: its cost reaches the
///   report through harga modal when the goods are sold.
/// Cancelled sales and cancelled kasbon are left out entirely: their money
/// was returned to the customer.
class ReportSummary {
  final double sales;
  final int transactionCount;
  final int itemsSold;
  final double grossProfit;

  /// Sales with an item whose harga modal is unknown (counted as 0).
  final int salesWithUnknownCost;
  final double expenses;

  /// Cash, QRIS and transfer sales in the period.
  final Map<PaymentMethod, double> paidSalesByMethod;

  /// Sales recorded as kasbon in the period (not cash yet).
  final double kasbonSales;

  /// Kasbon repayments received in the period.
  final double kasbonRepayments;

  /// Outstanding kasbon right now, regardless of period.
  final double kasbonOutstanding;

  const ReportSummary({
    required this.sales,
    required this.transactionCount,
    required this.itemsSold,
    required this.grossProfit,
    required this.salesWithUnknownCost,
    required this.expenses,
    required this.paidSalesByMethod,
    required this.kasbonSales,
    required this.kasbonRepayments,
    required this.kasbonOutstanding,
  });

  double get operatingProfit => grossProfit - expenses;
  bool get isEstimate => salesWithUnknownCost > 0;
  double get paidSales => paidSalesByMethod.values.fold(0.0, (s, v) => s + v);
  double get cashIn => paidSales + kasbonRepayments;
  bool get isEmpty =>
      transactionCount == 0 && kasbonRepayments == 0 && expenses == 0;

  /// [start] inclusive, [end] exclusive; a null [start] means no lower bound.
  factory ReportSummary.compute({
    required List<Transaction> transactions,
    required List<Debt> debts,
    required double expenses,
    required DateTime? start,
    required DateTime end,
  }) {
    bool inRange(DateTime t) =>
        (start == null || !t.isBefore(start)) && t.isBefore(end);

    final sales =
        transactions.where((t) => !t.isVoided && inRange(t.createdAt)).toList();
    final byMethod = <PaymentMethod, double>{};
    var kasbonSales = 0.0;
    for (final t in sales) {
      if (t.paymentMethod == PaymentMethod.kasbon) {
        kasbonSales += t.totalAmount;
      } else {
        byMethod[t.paymentMethod] =
            (byMethod[t.paymentMethod] ?? 0) + t.totalAmount;
      }
    }
    final repayments = debts
        .where((d) => !d.isCancelled)
        .expand((d) => d.payments)
        .where((p) => inRange(p.paidAt))
        .fold(0.0, (s, p) => s + p.amount);

    return ReportSummary(
      sales: sales.fold(0.0, (s, t) => s + t.totalAmount),
      transactionCount: sales.length,
      itemsSold: sales.fold(0, (s, t) => s + t.itemCount),
      grossProfit: sales.fold(0.0, (s, t) => s + t.profit),
      salesWithUnknownCost: sales.where((t) => t.hasUnknownCost).length,
      expenses: expenses,
      paidSalesByMethod: byMethod,
      kasbonSales: kasbonSales,
      kasbonRepayments: repayments,
      kasbonOutstanding: debts.fold(0.0, (s, d) => s + d.remaining),
    );
  }
}
