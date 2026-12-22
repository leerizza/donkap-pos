import 'package:equatable/equatable.dart';

import '../../../transaction/domain/entities/transaction.dart';

class CheckoutLine extends Equatable {
  final String productId;
  final String productName;
  final int quantity;
  final double unitPrice;

  /// Exact line total when unit prices make it differ from
  /// unitPrice × quantity.
  final double? lineTotal;

  /// 1000 when [quantity] is grams and [unitPrice] is per kg.
  final int priceBasis;

  const CheckoutLine({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    this.lineTotal,
    this.priceBasis = 1,
  });

  double get total => lineTotal ?? unitPrice * quantity / priceBasis;

  @override
  List<Object?> get props =>
      [productId, productName, quantity, unitPrice, lineTotal, priceBasis];
}

/// Everything needed to record one sale. [operationId] is created once per
/// checkout screen and becomes the transaction id, so submitting the same
/// request twice records the sale once.
class CheckoutRequest extends Equatable {
  final String operationId;
  final List<CheckoutLine> lines;
  final double discountAmount;
  final PaymentMethod paymentMethod;
  final double cashReceived;
  final String customerName;
  final String customerPhone;
  final DateTime createdAt;

  const CheckoutRequest({
    required this.operationId,
    required this.lines,
    required this.discountAmount,
    required this.paymentMethod,
    this.cashReceived = 0,
    this.customerName = '',
    this.customerPhone = '',
    required this.createdAt,
  });

  double get subtotal => lines.fold(0.0, (s, l) => s + l.total);
  double get total =>
      (subtotal - discountAmount).clamp(0, double.infinity).toDouble();

  @override
  List<Object?> get props => [
        operationId,
        lines,
        discountAmount,
        paymentMethod,
        cashReceived,
        customerName,
        customerPhone,
        createdAt,
      ];
}
