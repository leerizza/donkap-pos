import 'package:hive/hive.dart';
import '../../domain/entities/transaction.dart';
import 'transaction_item_model.dart';

part 'transaction_model.g.dart';

@HiveType(typeId: 3)
class TransactionModel extends Transaction {
  @override
  @HiveField(0)
  final String id;

  @HiveField(1)
  final int createdAtMs;

  @HiveField(2)
  final List<TransactionItemModel> itemModels;

  @override
  @HiveField(3)
  final double totalAmount;

  @HiveField(4)
  final String? invoiceNumberRaw;

  @HiveField(5)
  final String? paymentMethodRaw;

  @HiveField(6)
  final double? cashReceivedRaw;

  @HiveField(7)
  final double? discountAmountRaw;

  @HiveField(8)
  final int? voidedAtMs;

  @HiveField(9)
  final String? voidReasonRaw;

  @HiveField(10)
  final String? customerNameRaw;
  @HiveField(11)
  final double? refundAmountRaw;

  TransactionModel({
    required this.id,
    required this.createdAtMs,
    required this.itemModels,
    required this.totalAmount,
    this.invoiceNumberRaw,
    this.paymentMethodRaw,
    this.cashReceivedRaw,
    this.discountAmountRaw,
    this.voidedAtMs,
    this.voidReasonRaw,
    this.customerNameRaw,
    this.refundAmountRaw,
  }) : super(
          id: id,
          invoiceNumber: invoiceNumberRaw ?? '',
          createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
          items: itemModels,
          totalAmount: totalAmount,
          paymentMethod: PaymentMethodLabel.fromName(paymentMethodRaw),
          cashReceived: cashReceivedRaw ?? 0,
          discountAmount: discountAmountRaw ?? 0,
          voidedAt: voidedAtMs == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(voidedAtMs),
          voidReason: voidReasonRaw ?? '',
          customerName: customerNameRaw ?? '',
          refundAmount: refundAmountRaw ?? 0,
        );

  factory TransactionModel.fromEntity(Transaction tx) {
    return TransactionModel(
      id: tx.id,
      createdAtMs: tx.createdAt.millisecondsSinceEpoch,
      itemModels: tx.items.map(TransactionItemModel.fromEntity).toList(),
      totalAmount: tx.totalAmount,
      invoiceNumberRaw: tx.invoiceNumber,
      paymentMethodRaw: tx.paymentMethod.name,
      cashReceivedRaw: tx.cashReceived,
      discountAmountRaw: tx.discountAmount,
      voidedAtMs: tx.voidedAt?.millisecondsSinceEpoch,
      voidReasonRaw: tx.voidReason,
      customerNameRaw: tx.customerName,
      refundAmountRaw: tx.refundAmount,
    );
  }
}
