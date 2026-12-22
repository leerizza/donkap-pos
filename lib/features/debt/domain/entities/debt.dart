import 'package:equatable/equatable.dart';

class DebtPayment extends Equatable {
  final String id;
  final double amount;
  final DateTime paidAt;
  final String note;

  const DebtPayment({
    required this.id,
    required this.amount,
    required this.paidAt,
    this.note = '',
  });

  @override
  List<Object?> get props => [id, amount, paidAt, note];
}

/// One kasbon entry: a customer owes [amount], reduced by [payments].
class Debt extends Equatable {
  final String id;
  final String customerName;
  final String phone;
  final double amount;
  final String note;
  final DateTime createdAt;

  /// Source sale when the kasbon came from checkout; empty for manual entries.
  final String transactionId;
  final List<DebtPayment> payments;

  /// Set when the source sale was cancelled, or a manual entry without
  /// payments was cancelled; the remaining balance is no longer owed but
  /// the entry and its payment history are kept.
  final DateTime? cancelledAt;

  const Debt({
    required this.id,
    required this.customerName,
    this.phone = '',
    required this.amount,
    this.note = '',
    required this.createdAt,
    this.transactionId = '',
    this.payments = const [],
    this.cancelledAt,
  });

  bool get isCancelled => cancelledAt != null;

  double get paid => payments.fold(0.0, (s, p) => s + p.amount);
  double get remaining =>
      isCancelled ? 0 : (amount - paid).clamp(0, double.infinity);
  bool get isPaid => remaining <= 0;

  Debt copyWith(
      {String? phone, List<DebtPayment>? payments, DateTime? cancelledAt}) {
    return Debt(
      id: id,
      customerName: customerName,
      phone: phone ?? this.phone,
      amount: amount,
      note: note,
      createdAt: createdAt,
      transactionId: transactionId,
      payments: payments ?? this.payments,
      cancelledAt: cancelledAt ?? this.cancelledAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        customerName,
        phone,
        amount,
        note,
        createdAt,
        transactionId,
        payments,
        cancelledAt
      ];
}

/// All kasbon entries of one customer, grouped by name.
class CustomerDebt {
  final String name;
  final List<Debt> debts;

  CustomerDebt(this.name, this.debts);

  String get phone => debts
      .map((d) => d.phone)
      .firstWhere((p) => p.isNotEmpty, orElse: () => '');

  /// Owed over all entries still in force: a cancelled entry is no longer
  /// owed, so it must not show up as paid.
  double get total =>
      debts.where((d) => !d.isCancelled).fold(0.0, (s, d) => s + d.amount);
  double get remaining => debts.fold(0.0, (s, d) => s + d.remaining);
  bool get isPaid => remaining <= 0;
  DebtPayment? get lastPayment {
    final all = debts.expand((d) => d.payments).toList();
    if (all.isEmpty) return null;
    return all.reduce((a, b) => a.paidAt.isAfter(b.paidAt) ? a : b);
  }

  DateTime get lastActivity => debts
      .expand((d) => [d.createdAt, ...d.payments.map((p) => p.paidAt)])
      .reduce((a, b) => a.isAfter(b) ? a : b);

  static String keyOf(String name) => name.trim().toLowerCase();

  /// Spreads a payment of [amount] over [customerName]'s unpaid entries,
  /// oldest first. Returns only the entries that received a payment; any
  /// amount above the total owed is ignored.
  static List<Debt> allocatePayment(
    List<Debt> debts, {
    required String customerName,
    required double amount,
    required DateTime paidAt,
    required String Function() newId,
    String note = '',
  }) {
    final key = keyOf(customerName);
    final open = debts
        .where((d) => keyOf(d.customerName) == key && !d.isPaid)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    var left = amount;
    final updated = <Debt>[];
    for (final d in open) {
      if (left <= 0) break;
      final pay = left < d.remaining ? left : d.remaining;
      left -= pay;
      updated.add(d.copyWith(payments: [
        ...d.payments,
        DebtPayment(id: newId(), amount: pay, paidAt: paidAt, note: note),
      ]));
    }
    return updated;
  }

  static List<CustomerDebt> group(List<Debt> debts) {
    final map = <String, List<Debt>>{};
    for (final d in debts) {
      map.putIfAbsent(keyOf(d.customerName), () => []).add(d);
    }
    final list = map.values.map((ds) {
      ds.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return CustomerDebt(ds.last.customerName, ds);
    }).toList();
    list.sort((a, b) {
      if (a.isPaid != b.isPaid) return a.isPaid ? 1 : -1;
      return b.lastActivity.compareTo(a.lastActivity);
    });
    return list;
  }
}
