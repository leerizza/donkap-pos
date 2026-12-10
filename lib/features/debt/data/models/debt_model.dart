import 'package:hive/hive.dart';
import '../../domain/entities/debt.dart';

part 'debt_model.g.dart';

@HiveType(typeId: 6)
class DebtPaymentModel extends DebtPayment {
  @override
  @HiveField(0)
  final String id;
  @override
  @HiveField(1)
  final double amount;
  @HiveField(2)
  final int paidAtMs;
  @override
  @HiveField(3)
  final String note;

  DebtPaymentModel({
    required this.id,
    required this.amount,
    required this.paidAtMs,
    this.note = '',
  }) : super(
          id: id,
          amount: amount,
          paidAt: DateTime.fromMillisecondsSinceEpoch(paidAtMs),
          note: note,
        );

  factory DebtPaymentModel.fromEntity(DebtPayment p) => DebtPaymentModel(
        id: p.id,
        amount: p.amount,
        paidAtMs: p.paidAt.millisecondsSinceEpoch,
        note: p.note,
      );
}

@HiveType(typeId: 5)
class DebtModel extends Debt {
  @override
  @HiveField(0)
  final String id;
  @override
  @HiveField(1)
  final String customerName;
  @override
  @HiveField(2)
  final String phone;
  @override
  @HiveField(3)
  final double amount;
  @override
  @HiveField(4)
  final String note;
  @HiveField(5)
  final int createdAtMs;
  @override
  @HiveField(6)
  final String transactionId;
  @HiveField(7)
  final List<DebtPaymentModel> paymentModels;
  @HiveField(8)
  final int? cancelledAtMs;

  DebtModel({
    required this.id,
    required this.customerName,
    this.phone = '',
    required this.amount,
    this.note = '',
    required this.createdAtMs,
    this.transactionId = '',
    this.paymentModels = const [],
    this.cancelledAtMs,
  }) : super(
          id: id,
          customerName: customerName,
          phone: phone,
          amount: amount,
          note: note,
          createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
          transactionId: transactionId,
          payments: paymentModels,
          cancelledAt: cancelledAtMs == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(cancelledAtMs),
        );

  factory DebtModel.fromEntity(Debt d) => DebtModel(
        id: d.id,
        customerName: d.customerName,
        phone: d.phone,
        amount: d.amount,
        note: d.note,
        createdAtMs: d.createdAt.millisecondsSinceEpoch,
        transactionId: d.transactionId,
        paymentModels: d.payments.map(DebtPaymentModel.fromEntity).toList(),
        cancelledAtMs: d.cancelledAt?.millisecondsSinceEpoch,
      );
}
