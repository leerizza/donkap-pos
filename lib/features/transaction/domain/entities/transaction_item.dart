import 'package:equatable/equatable.dart';

import '../../../../core/utils/app_formatters.dart';

class TransactionItem extends Equatable {
  final String productId;
  final String productName;
  final double price;
  final int quantity;
  final double total;

  /// Harga modal per unit at the moment of sale; 0 when unknown.
  final double costPrice;

  /// Whether this sale deducted stock. Null for sales recorded before
  /// stock tracking existed (they deducted with a floor of 0).
  final bool? stockDeducted;

  /// Base units [price] and [costPrice] are for: 1000 when the product was
  /// sold by weight ([quantity] in grams, prices per kg), otherwise 1.
  final int priceBasis;

  const TransactionItem({
    required this.productId,
    required this.productName,
    required this.price,
    required this.quantity,
    required this.total,
    this.costPrice = 0,
    this.stockDeducted,
    this.priceBasis = 1,
  });

  bool get byWeight => priceBasis > 1;

  double get totalCost => costPrice * quantity / priceBasis;

  /// Counted as one item per weighed line in "barang terjual".
  int get pieces => byWeight ? 1 : quantity;

  /// "0,25 kg" or "3".
  String get qtyText => byWeight ? AppFormatters.kg(quantity) : '$quantity';

  @override
  List<Object?> get props => [
        productId,
        productName,
        price,
        quantity,
        total,
        costPrice,
        stockDeducted,
        priceBasis,
      ];
}
