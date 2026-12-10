import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/purchase.dart';
import '../../domain/usecases/purchase_usecases.dart';

abstract class PurchaseEvent extends Equatable {
  const PurchaseEvent();
  @override
  List<Object> get props => [];
}

class LoadPurchases extends PurchaseEvent {}

class SavePurchase extends PurchaseEvent {
  final Purchase purchase;
  const SavePurchase(this.purchase);
  @override
  List<Object> get props => [purchase];
}

class PurchaseState extends Equatable {
  final List<Purchase> purchases;
  final bool loaded;
  final String? error;
  final bool submitting;

  /// Id of the purchase that was just stored durably (one-shot).
  final String? savedId;

  const PurchaseState({
    this.purchases = const [],
    this.loaded = false,
    this.error,
    this.submitting = false,
    this.savedId,
  });

  /// Supplier names used before, most recent first.
  List<String> get suppliers {
    final seen = <String>{};
    return [
      for (final p in purchases)
        if (p.supplier.isNotEmpty && seen.add(p.supplier.toLowerCase()))
          p.supplier
    ];
  }

  @override
  List<Object?> get props => [purchases, loaded, error, submitting, savedId];
}

class PurchaseBloc extends Bloc<PurchaseEvent, PurchaseState> {
  final GetPurchasesUseCase getPurchasesUseCase;
  final SavePurchaseUseCase savePurchaseUseCase;

  PurchaseBloc({
    required this.getPurchasesUseCase,
    required this.savePurchaseUseCase,
  }) : super(const PurchaseState()) {
    on<LoadPurchases>((event, emit) async {
      final result = await getPurchasesUseCase(NoParams());
      result.fold(
        (f) => emit(PurchaseState(
            purchases: state.purchases, loaded: true, error: f.message)),
        (list) => emit(PurchaseState(purchases: list, loaded: true)),
      );
    });
    on<SavePurchase>((event, emit) async {
      if (state.submitting) return;
      emit(PurchaseState(
          purchases: state.purchases, loaded: state.loaded, submitting: true));
      final result = await savePurchaseUseCase(event.purchase);
      await result.fold(
        (f) async => emit(PurchaseState(
            purchases: state.purchases, loaded: true, error: f.message)),
        (_) async {
          final list = await getPurchasesUseCase(NoParams());
          emit(PurchaseState(
            purchases: list.getOrElse((_) => state.purchases),
            loaded: true,
            savedId: event.purchase.id,
          ));
        },
      );
    });
  }
}
