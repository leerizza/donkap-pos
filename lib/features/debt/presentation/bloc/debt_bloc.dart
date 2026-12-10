import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/debt.dart';
import '../../domain/usecases/debt_usecases.dart';

part 'debt_event.dart';
part 'debt_state.dart';

class DebtBloc extends Bloc<DebtEvent, DebtState> {
  final GetDebtsUseCase getDebtsUseCase;
  final SaveDebtsUseCase saveDebtsUseCase;
  final DeleteDebtsUseCase deleteDebtsUseCase;

  DebtBloc({
    required this.getDebtsUseCase,
    required this.saveDebtsUseCase,
    required this.deleteDebtsUseCase,
  }) : super(const DebtState()) {
    on<LoadDebts>(_onLoad);
    on<AddDebt>(_onAdd);
    on<PayCustomerDebt>(_onPay);
    on<DeleteDebt>(_onDelete);
    on<RemoveDebtsOfTransaction>(_onRemoveForTransaction);
  }

  Future<void> _onLoad(LoadDebts event, Emitter<DebtState> emit) async {
    final result = await getDebtsUseCase(NoParams());
    result.fold(
      (f) => emit(state.copyWith(status: DebtStatus.error, message: f.message)),
      (debts) => emit(state.copyWith(status: DebtStatus.loaded, debts: debts)),
    );
  }

  Future<void> _onAdd(AddDebt event, Emitter<DebtState> emit) async {
    await _commit(saveDebtsUseCase([event.debt]), emit, 'Kasbon dicatat');
  }

  /// Applies a payment to the customer's oldest unpaid entries first.
  Future<void> _onPay(PayCustomerDebt event, Emitter<DebtState> emit) async {
    final key = CustomerDebt.keyOf(event.customerName);
    final open = state.debts
        .where((d) => CustomerDebt.keyOf(d.customerName) == key && !d.isPaid)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    var left = event.amount;
    final now = DateTime.now();
    final updated = <Debt>[];
    for (final d in open) {
      if (left <= 0) break;
      final pay = left < d.remaining ? left : d.remaining;
      left -= pay;
      updated.add(d.copyWith(payments: [
        ...d.payments,
        DebtPayment(
            id: const Uuid().v4(), amount: pay, paidAt: now, note: event.note),
      ]));
    }
    if (updated.isEmpty) return;
    await _commit(saveDebtsUseCase(updated), emit, 'Pembayaran dicatat');
  }

  Future<void> _onDelete(DeleteDebt event, Emitter<DebtState> emit) async {
    await _commit(deleteDebtsUseCase([event.id]), emit, 'Kasbon dihapus');
  }

  Future<void> _onRemoveForTransaction(
      RemoveDebtsOfTransaction event, Emitter<DebtState> emit) async {
    final ids = state.debts
        .where((d) => d.transactionId == event.transactionId)
        .map((d) => d.id)
        .toList();
    if (ids.isEmpty) return;
    await _commit(deleteDebtsUseCase(ids), emit, null);
  }

  Future<void> _commit(Future<Either<Failure, void>> op, Emitter<DebtState> emit,
      String? successMessage) async {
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
