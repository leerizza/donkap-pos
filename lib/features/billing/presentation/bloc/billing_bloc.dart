import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import '../../domain/entities/cart_item.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/product/domain/usecases/product_usecases.dart';

part 'billing_event.dart';
part 'billing_state.dart';

class BillingBloc extends Bloc<BillingEvent, BillingState> {
  final GetProductByBarcodeUseCase getProductByBarcodeUseCase;

  BillingBloc({required this.getProductByBarcodeUseCase})
      : super(const BillingState()) {
    on<ScanBarcodeEvent>(_onScanBarcode);
    on<AddProductToCartEvent>(_onAddProductToCart);
    on<RemoveProductFromCartEvent>(_onRemoveProductFromCart);
    on<UpdateQuantityEvent>(_onUpdateQuantity);
    on<ClearCartEvent>(_onClearCart);
    on<ApplyDiscountEvent>(_onApplyDiscount);
  }

  Future<void> _onScanBarcode(
      ScanBarcodeEvent event, Emitter<BillingState> emit) async {
    final result = await getProductByBarcodeUseCase(event.barcode);
    result.fold(
      (failure) {
        emit(state.copyWith(
            error: 'Barcode ${event.barcode} belum terdaftar',
            clearError: false));
        emit(state.copyWith(clearError: true));
      },
      (product) {
        add(AddProductToCartEvent(product));
      },
    );
  }

  void _onAddProductToCart(
      AddProductToCartEvent event, Emitter<BillingState> emit) {
    final cleanState = state.copyWith(clearError: true);

    final existingIndex = cleanState.cartItems
        .indexWhere((item) => item.product.id == event.product.id);

    final currentQty =
        existingIndex >= 0 ? cleanState.cartItems[existingIndex].quantity : 0;

    // Block oversell: only enforce if stock is tracked (> 0)
    final newQty = currentQty + event.quantity;
    if (event.product.stock > 0 && newQty > event.product.stock) {
      emit(cleanState.copyWith(
          error:
              'Stok tidak cukup. Sisa stok: ${event.product.stock - currentQty}',
          clearError: false));
      emit(state.copyWith(clearError: true));
      return;
    }

    if (existingIndex >= 0) {
      final backendItems = List<CartItem>.from(cleanState.cartItems);
      backendItems[existingIndex] =
          cleanState.cartItems[existingIndex].copyWith(quantity: newQty);
      emit(cleanState.copyWith(cartItems: backendItems));
    } else {
      final newItem = CartItem(product: event.product, quantity: newQty);
      emit(cleanState.copyWith(cartItems: [...cleanState.cartItems, newItem]));
    }
  }

  void _onRemoveProductFromCart(
      RemoveProductFromCartEvent event, Emitter<BillingState> emit) {
    final updatedList = state.cartItems
        .where((item) => item.product.id != event.productId)
        .toList();
    emit(state.copyWith(cartItems: updatedList));
  }

  void _onUpdateQuantity(
      UpdateQuantityEvent event, Emitter<BillingState> emit) {
    if (event.quantity <= 0) {
      add(RemoveProductFromCartEvent(event.productId));
      return;
    }

    final index = state.cartItems
        .indexWhere((item) => item.product.id == event.productId);

    if (index >= 0) {
      final product = state.cartItems[index].product;
      if (product.stock > 0 && event.quantity > product.stock) {
        emit(state.copyWith(
            error: 'Stok tidak cukup. Sisa stok: ${product.stock}',
            clearError: false));
        emit(state.copyWith(clearError: true));
        return;
      }
    }
    if (index >= 0) {
      final items = List<CartItem>.from(state.cartItems);
      items[index] = items[index].copyWith(quantity: event.quantity);
      emit(state.copyWith(cartItems: items));
    }
  }

  void _onClearCart(ClearCartEvent event, Emitter<BillingState> emit) {
    emit(const BillingState());
  }

  void _onApplyDiscount(ApplyDiscountEvent event, Emitter<BillingState> emit) {
    emit(state.copyWith(
      discountInput: event.input.clamp(0, double.infinity),
      discountType: event.discountType,
    ));
  }
}
