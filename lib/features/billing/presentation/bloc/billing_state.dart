part of 'billing_bloc.dart';

enum DiscountType { nominal, percent }

class BillingState extends Equatable {
  final List<CartItem> cartItems;
  final String? error;
  final double discountInput;
  final DiscountType discountType;

  const BillingState({
    this.cartItems = const [],
    this.error,
    this.discountInput = 0,
    this.discountType = DiscountType.nominal,
  });

  int get itemCount => cartItems.fold(0, (s, i) => s + i.quantity);

  double get subtotal => cartItems.fold(0, (sum, item) => sum + item.total);

  double get discountAmount {
    // Whole rupiah: percent discounts round half-up to the nearest rupiah.
    if (discountType == DiscountType.percent) {
      return (subtotal * discountInput / 100)
          .roundToDouble()
          .clamp(0, subtotal);
    }
    return discountInput.roundToDouble().clamp(0, subtotal);
  }

  double get totalAmount =>
      (subtotal - discountAmount).clamp(0, double.infinity);

  BillingState copyWith({
    List<CartItem>? cartItems,
    String? error,
    bool clearError = false,
    double? discountInput,
    DiscountType? discountType,
  }) {
    return BillingState(
      cartItems: cartItems ?? this.cartItems,
      error: clearError ? null : (error ?? this.error),
      discountInput: discountInput ?? this.discountInput,
      discountType: discountType ?? this.discountType,
    );
  }

  @override
  List<Object?> get props => [cartItems, error, discountInput, discountType];
}
