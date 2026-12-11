import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/debt.dart';
import '../../domain/usecases/debt_usecases.dart';

part 'debt_event.dart';
part 'debt_state.dart';

class DebtBloc extends Bloc<DebtEvent, DebtState> {
  final GetDebtsUseCase getDebtsUseCase;
  final AddDebtUseCase addDebtUseCase;
  final PayDebtUseCase payDebtUseCase;
  final CancelDebtUseCase cancelDebtUseCase;

  DebtBloc({
    required this.getDebtsUseCase,
    required this.addDebtUseCase,
    required this.payDebtUseCase,
    required this.cancelDebtUseCase,
  }) : super(const DebtState()) {
    on<LoadDebts>(_onLoad);
    on<AddDebt>(_onAdd);
    on<PayCustomerDebt>(_onPay);
    on<CancelDebt>(_onCancel);
  }

  Future<void> _onLoad(LoadDebts event, Emitter<DebtState> emit) async {
    final result = await getDebtsUseCase(NoParams());
    result.fold(
      (f) => emit(state.copyWith(status: DebtStatus.error, message: f.message)),
      (debts) => emit(state.copyWith(status: DebtStatus.loaded, debts: debts)),
    );
  }

  Future<void> _onAdd(AddDebt event, Emitter<DebtState> emit) async {
    await _commit(addDebtUseCase(event.debt), emit, 'Kasbon dicatat');
  }

  /// Applies a payment to the customer's oldest unpaid entries first.
  Future<void> _onPay(PayCustomerDebt event, Emitter<DebtState> emit) async {
    await _commit(
        payDebtUseCase(DebtPaymentParams(event.customerName, event.amount,
            note: event.note)),
        emit,
        'Pembayaran dicatat');
  }

  Future<void> _onCancel(CancelDebt event, Emitter<DebtState> emit) async {
    await _commit(cancelDebtUseCase(event.id), emit, 'Kasbon dibatalkan');
  }

  Future<void> _commit(Future<Either<Failure, void>> op,
      Emitter<DebtState> emit, String? successMessage) async {
    final result = await op;
    await result.fold(
      (f) async =>
          emit(state.copyWith(status: DebtStatus.error, message: f.message)),
      (_) async {
        final debts = await getDebtsUseCase(NoParams());
        debts.fold(
          (f) => emit(
              state.copyWith(status: DebtStatus.error, message: f.message)),
          (list) => emit(state.copyWith(
              status: DebtStatus.loaded, debts: list, message: successMessage)),
        );
      },
    );
  }
}
