import 'package:equatable/equatable.dart';

import '../../debt/domain/entities/debt.dart';
import '../../expense/domain/entities/expense.dart';
import '../../transaction/domain/entities/transaction.dart';

/// Money put into or taken out of the drawer by hand (modal tambahan,
/// setor ke bank, ambil untuk belanja…).
class CashEntry extends Equatable {
  final String id;
  final bool isIn;
  final double amount;
  final String note;
  final DateTime at;

  const CashEntry({
    required this.id,
    required this.isIn,
    required this.amount,
    this.note = '',
    required this.at,
  });

  @override
  List<Object?> get props => [id, isIn, amount, note, at];
}

/// One cashier shift: opened with a counted float, closed with a count.
class CashSession extends Equatable {
  final String id;
  final DateTime openedAt;
  final double openingBalance;
  final List<CashEntry> entries;
  final DateTime? closedAt;
  final double? countedCash;
  final String closingNote;

  /// Figures frozen at closing, so later edits cannot change a closed shift.
  final CashSummary? closedSummary;

  const CashSession({
    required this.id,
    required this.openedAt,
    required this.openingBalance,
    this.entries = const [],
    this.closedAt,
    this.countedCash,
    this.closingNote = '',
    this.closedSummary,
  });

  bool get isOpen => closedAt == null;
  double? get difference => countedCash == null || closedSummary == null
      ? null
      : countedCash! - closedSummary!.expected;

  @override
  List<Object?> get props => [
        id,
        openedAt,
        openingBalance,
        entries,
        closedAt,
        countedCash,
        closingNote,
        closedSummary,
      ];
}

/// What should be in the drawer. Only physical cash: QRIS and transfer are
/// listed for information but never added to [expected].
class CashSummary extends Equatable {
  final double openingBalance;
  final double cashSales;
  final double kasbonPayments;
  final double cashIn;
  final double refunds;
  final double cashOut;
  final double cashExpenses;
  final double nonCashSales;

  const CashSummary({
    required this.openingBalance,
    required this.cashSales,
    required this.kasbonPayments,
    required this.cashIn,
    required this.refunds,
    required this.cashOut,
    required this.cashExpenses,
    required this.nonCashSales,
  });

  double get expected =>
      openingBalance +
      cashSales +
      kasbonPayments +
      cashIn -
      refunds -
      cashOut -
      cashExpenses;

  /// Rules (see docs/CASH_REGISTER.md):
  /// - cash sales made during the shift count, also ones cancelled later in
  ///   the shift — their refund is counted in [refunds], so they net to 0;
  /// - refunds = refundAmount of cash and kasbon sales cancelled during the
  ///   shift (QRIS/transfer refunds do not come from the drawer);
  /// - every kasbon repayment received during the shift is cash (payments
  ///   have no method yet);
  /// - only expenses marked "dari laci" for this shift.
  factory CashSummary.compute({
    required CashSession session,
    required DateTime end,
    required List<Transaction> transactions,
    required List<Debt> debts,
    required List<Expense> expenses,
  }) {
    final start = session.openedAt;
    bool inShift(DateTime t) => !t.isBefore(start) && t.isBefore(end);

    var cashSales = 0.0, nonCash = 0.0, refunds = 0.0;
    for (final t in transactions) {
      if (inShift(t.createdAt)) {
        if (t.paymentMethod == PaymentMethod.cash) {
          cashSales += t.totalAmount;
        } else if (t.paymentMethod != PaymentMethod.kasbon && !t.isVoided) {
          nonCash += t.totalAmount;
        }
      }
      final voidedAt = t.voidedAt;
      if (voidedAt != null &&
          inShift(voidedAt) &&
          (t.paymentMethod == PaymentMethod.cash ||
              t.paymentMethod == PaymentMethod.kasbon)) {
        refunds += t.refundAmount;
      }
    }
    final payments = debts
        .expand((d) => d.payments)
        .where((p) => inShift(p.paidAt))
        .fold(0.0, (s, p) => s + p.amount);
    final drawerExpenses = expenses
        .where((e) => e.cashSessionId == session.id)
        .fold(0.0, (s, e) => s + e.amount);
    final entries = session.entries.where((e) => inShift(e.at));

    return CashSummary(
      openingBalance: session.openingBalance,
      cashSales: cashSales,
      kasbonPayments: payments,
      cashIn: entries.where((e) => e.isIn).fold(0.0, (s, e) => s + e.amount),
      refunds: refunds,
      cashOut: entries.where((e) => !e.isIn).fold(0.0, (s, e) => s + e.amount),
      cashExpenses: drawerExpenses,
      nonCashSales: nonCash,
    );
  }

  Map<String, double> toMap() => {
        'openingBalance': openingBalance,
        'cashSales': cashSales,
        'kasbonPayments': kasbonPayments,
        'cashIn': cashIn,
        'refunds': refunds,
        'cashOut': cashOut,
        'cashExpenses': cashExpenses,
        'nonCashSales': nonCashSales,
      };

  factory CashSummary.fromMap(Map m) {
    double v(String k) => (m[k] as num?)?.toDouble() ?? 0;
    return CashSummary(
      openingBalance: v('openingBalance'),
      cashSales: v('cashSales'),
      kasbonPayments: v('kasbonPayments'),
      cashIn: v('cashIn'),
      refunds: v('refunds'),
      cashOut: v('cashOut'),
      cashExpenses: v('cashExpenses'),
      nonCashSales: v('nonCashSales'),
    );
  }

  @override
  List<Object?> get props => toMap().values.toList();
}
