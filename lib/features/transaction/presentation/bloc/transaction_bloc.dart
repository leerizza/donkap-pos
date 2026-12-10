import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/usecases/transaction_usecases.dart';
import '../../../../core/usecase/usecase.dart';

part 'transaction_event.dart';
part 'transaction_state.dart';

class TransactionBloc extends Bloc<TransactionEvent, TransactionState> {
  final GetTransactionsUseCase getTransactionsUseCase;

  TransactionBloc({
    required this.getTransactionsUseCase,
  }) : super(TransactionInitial()) {
    on<LoadTransactionsEvent>(_onLoad);
  }

  Future<void> _onLoad(
      LoadTransactionsEvent event, Emitter<TransactionState> emit) async {
    // Keep showing the current list while reloading so screens don't flash.
    if (state is! TransactionLoaded) emit(TransactionLoading());
    final result = await getTransactionsUseCase(NoParams());
    result.fold(
      (failure) => emit(TransactionError(failure.message)),
      (transactions) => emit(TransactionLoaded(transactions)),
    );
  }
}
