import 'package:equatable/equatable.dart';
import 'transaction_item.dart';

enum PaymentMethod { cash, qris, transfer, kasbon }

extension PaymentMethodLabel on PaymentMethod {
  String get label => switch (this) {
        PaymentMethod.cash => 'Tunai',
        PaymentMethod.qris => 'QRIS',
        PaymentMethod.transfer => 'Transfer',
        PaymentMethod.kasbon => 'Kasbon',
      };

  static PaymentMethod fromName(String? name) => PaymentMethod.values
      .firstWhere((m) => m.name == name, orElse: () => PaymentMethod.qris);
}

class Transaction extends Equatable {
  final String id;
  final String invoiceNumber;
  final DateTime createdAt;
  final List<TransactionItem> items;
  final double totalAmount;
  final PaymentMethod paymentMethod;
  final double cashReceived;
  final double discountAmount;

  /// Set when the sale was cancelled; cancelled sales are excluded from reports.
  final DateTime? voidedAt;
  final String voidReason;

  /// Customer name for kasbon (pay-later) sales.
  final String customerName;

  /// Money returned to the customer when the sale was cancelled.
  final double refundAmount;

  const Transaction({
    required this.id,
    required this.invoiceNumber,
    required this.createdAt,
    required this.items,
    required this.totalAmount,
    this.paymentMethod = PaymentMethod.qris,
    this.cashReceived = 0,
    this.discountAmount = 0,
    this.voidedAt,
    this.voidReason = '',
    this.customerName = '',
    this.refundAmount = 0,
  });

  bool get isVoided => voidedAt != null;

  double get change =>
      paymentMethod == PaymentMethod.cash ? cashReceived - totalAmount : 0;

  double get subtotal => totalAmount + discountAmount;

  int get itemCount => items.fold(0, (s, i) => s + i.quantity);

  double get totalCost => items.fold(0.0, (s, i) => s + i.totalCost);

  /// Laba kotor: sales after discount minus cost of goods.
  double get profit => totalAmount - totalCost;

  /// True when some item was sold without a known harga modal.
  bool get hasUnknownCost => items.any((i) => i.costPrice <= 0);

  Transaction copyWith(
      {DateTime? voidedAt, String? voidReason, double? refundAmount}) {
    return Transaction(
      id: id,
      invoiceNumber: invoiceNumber,
      createdAt: createdAt,
      items: items,
      totalAmount: totalAmount,
      paymentMethod: paymentMethod,
      cashReceived: cashReceived,
      discountAmount: discountAmount,
      voidedAt: voidedAt ?? this.voidedAt,
      voidReason: voidReason ?? this.voidReason,
      customerName: customerName,
      refundAmount: refundAmount ?? this.refundAmount,
    );
  }

  @override
  List<Object?> get props => [
        id,
        invoiceNumber,
        createdAt,
        items,
        totalAmount,
        paymentMethod,
        cashReceived,
        discountAmount,
        voidedAt,
        voidReason,
        customerName,
        refundAmount,
      ];
}
