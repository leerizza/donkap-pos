import 'package:equatable/equatable.dart';

class TransactionItem extends Equatable {
  final String productId;
  final String productName;
  final double price;
  final int quantity;
  final double total;

  /// Harga modal per unit at the moment of sale; 0 when unknown.
  final double costPrice;

  const TransactionItem({
    required this.productId,
    required this.productName,
    required this.price,
    required this.quantity,
    required this.total,
    this.costPrice = 0,
  });

  double get totalCost => costPrice * quantity;

  @override
  List<Object> get props =>
      [productId, productName, price, quantity, total, costPrice];
}
