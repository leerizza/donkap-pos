import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:equatable/equatable.dart';
import '../../domain/entities/cart_item.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/product/domain/usecases/product_usecases.dart';

import '../../../product/domain/stock_rules.dart';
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
    on<SyncCartProductsEvent>(_onSyncCartProducts);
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
        // The Kasir page asks the weight before it gets here; a weight
        // product must never go in as 1 gram.
        if (product.soldByWeight) {
          emit(state.copyWith(
              error: '${product.name} dijual per kg: pilih beratnya.'));
          emit(state.copyWith(clearError: true));
          return;
        }
        add(AddProductToCartEvent(product,
            quantity: product.quantityForBarcode(event.barcode) ?? 1,
            fromScan: true));
      },
    );
  }

  void _onAddProductToCart(
      AddProductToCartEvent event, Emitter<BillingState> emit) {
    final cleanState = state.copyWith(clearError: true);
    final added = cleanState.copyWith(
        scanAdded: state.scanAdded + (event.fromScan ? 1 : 0));

    final existingIndex = cleanState.cartItems
        .indexWhere((item) => item.product.id == event.product.id);

    final currentQty =
        existingIndex >= 0 ? cleanState.cartItems[existingIndex].quantity : 0;

    final newQty = currentQty + event.quantity;
    final problem = StockRules.sellProblem(event.product, newQty);
    if (problem != null) {
      emit(cleanState.copyWith(error: problem, clearError: false));
      emit(state.copyWith(clearError: true));
      return;
    }

    if (existingIndex >= 0) {
      final backendItems = List<CartItem>.from(cleanState.cartItems);
      backendItems[existingIndex] =
          cleanState.cartItems[existingIndex].copyWith(quantity: newQty);
      emit(added.copyWith(cartItems: backendItems));
    } else {
      final newItem = CartItem(product: event.product, quantity: newQty);
      emit(added.copyWith(cartItems: [...cleanState.cartItems, newItem]));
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
      final problem = StockRules.sellProblem(
          state.cartItems[index].product, event.quantity);
      if (problem != null) {
        emit(state.copyWith(error: problem, clearError: false));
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
    emit(BillingState(scanAdded: state.scanAdded));
  }

  void _onSyncCartProducts(
      SyncCartProductsEvent event, Emitter<BillingState> emit) {
    if (state.cartItems.isEmpty) return;
    final byId = {for (final p in event.products) p.id: p};
    final kept = <CartItem>[];
    final removed = <String>[];
    for (final item in state.cartItems) {
      final fresh = byId[item.product.id];
      // Pieces would turn into grams (or back): take the line out.
      if (fresh == null || fresh.soldByWeight != item.product.soldByWeight) {
        removed.add(item.product.name);
      } else {
        kept.add(item.copyWith(product: fresh));
      }
    }
    if (listEquals(kept, state.cartItems)) return;
    final cleanState = state.copyWith(cartItems: kept, clearError: true);
    if (removed.isEmpty) {
      emit(cleanState);
      return;
    }
    emit(cleanState.copyWith(
        error: '${removed.join(', ')} dikeluarkan dari keranjang karena '
            'produknya dihapus atau cara jualnya diubah.'));
    emit(state.copyWith(clearError: true));
  }

  void _onApplyDiscount(ApplyDiscountEvent event, Emitter<BillingState> emit) {
    emit(state.copyWith(
      discountInput: event.input.clamp(0, double.infinity),
      discountType: event.discountType,
    ));
  }
}
