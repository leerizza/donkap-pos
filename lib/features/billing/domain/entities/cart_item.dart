import 'package:equatable/equatable.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';

class CartItem extends Equatable {
  final Product product;
  final int quantity;

  const CartItem({
    required this.product,
    this.quantity = 1,
  });

  double get total => product.lineTotal(quantity);

  /// Average per base unit, for display; [total] is the exact figure.
  /// Weight products: the price per kg.
  double get unitPrice => product.soldByWeight || quantity == 0
      ? product.price
      : total / quantity;
  bool get isWholesale =>
      !product.soldByWeight && total < product.price * quantity;

  CartItem copyWith({
    Product? product,
    int? quantity,
  }) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
    );
  }

  @override
  List<Object> get props => [product, quantity];
}
