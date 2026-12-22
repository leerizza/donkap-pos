part of 'billing_bloc.dart';

abstract class BillingEvent extends Equatable {
  const BillingEvent();
  @override
  List<Object> get props => [];
}

class ScanBarcodeEvent extends BillingEvent {
  final String barcode;
  const ScanBarcodeEvent(this.barcode);
  @override
  List<Object> get props => [barcode];
}

class AddProductToCartEvent extends BillingEvent {
  final Product product;
  final int quantity;

  /// Came from a barcode scan: a successful add bumps
  /// [BillingState.scanAdded] so the Kasir page can beep.
  final bool fromScan;
  const AddProductToCartEvent(this.product,
      {this.quantity = 1, this.fromScan = false});
  @override
  List<Object> get props => [product, quantity, fromScan];
}

class RemoveProductFromCartEvent extends BillingEvent {
  final String productId;
  const RemoveProductFromCartEvent(this.productId);
  @override
  List<Object> get props => [productId];
}

class UpdateQuantityEvent extends BillingEvent {
  final String productId;
  final int quantity;
  const UpdateQuantityEvent(this.productId, this.quantity);
  @override
  List<Object> get props => [productId, quantity];
}

class ClearCartEvent extends BillingEvent {}

/// The stored products changed (edit, delete, purchase…): cart lines take
/// the current price, units and stock.
class SyncCartProductsEvent extends BillingEvent {
  final List<Product> products;
  const SyncCartProductsEvent(this.products);
  @override
  List<Object> get props => [products];
}

class ApplyDiscountEvent extends BillingEvent {
  final double input;
  final DiscountType discountType;
  const ApplyDiscountEvent(this.input, this.discountType);
  @override
  List<Object> get props => [input, discountType];
}
