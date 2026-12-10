import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import '../../domain/entities/stock_adjustment.dart';
import '../../domain/usecases/stock_adjustment_usecases.dart';
import '../../../../core/usecase/usecase.dart';

part 'stock_adjustment_event.dart';
part 'stock_adjustment_state.dart';

class StockAdjustmentBloc
    extends Bloc<StockAdjustmentEvent, StockAdjustmentState> {
  final GetStockAdjustmentsUseCase getStockAdjustmentsUseCase;
  final CommitStockChangeUseCase commitStockChangeUseCase;

  StockAdjustmentBloc({
    required this.getStockAdjustmentsUseCase,
    required this.commitStockChangeUseCase,
  }) : super(const StockAdjustmentState()) {
    on<LoadStockAdjustments>(_onLoad);
    on<CommitStockChange>(_onCommit);
  }

  Future<void> _onLoad(
      LoadStockAdjustments event, Emitter<StockAdjustmentState> emit) async {
    emit(state.copyWith(status: StockAdjustmentStatus.loading));
    final result = await getStockAdjustmentsUseCase(NoParams());
    result.fold(
      (failure) => emit(state.copyWith(
          status: StockAdjustmentStatus.error, message: failure.message)),
      (adjustments) => emit(state.copyWith(
          status: StockAdjustmentStatus.loaded, adjustments: adjustments)),
    );
  }

  /// Success is emitted only after the journaled write returned.
  Future<void> _onCommit(
      CommitStockChange event, Emitter<StockAdjustmentState> emit) async {
    final id = event.request.operationId;
    emit(state.copyWith(
        status: StockAdjustmentStatus.submitting, operationId: id));
    final result = await commitStockChangeUseCase(event.request);
    result.fold(
      (failure) => emit(state.copyWith(
          status: StockAdjustmentStatus.error,
          message: failure.message,
          operationId: id)),
      (adjustment) {
        emit(state.copyWith(
            status: StockAdjustmentStatus.success,
            last: adjustment,
            operationId: id));
        add(LoadStockAdjustments());
      },
    );
  }
}
