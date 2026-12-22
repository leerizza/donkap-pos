import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/expense.dart';
import '../../domain/usecases/expense_usecases.dart';

abstract class ExpenseEvent extends Equatable {
  const ExpenseEvent();
  @override
  List<Object> get props => [];
}

class LoadExpenses extends ExpenseEvent {}

class SaveExpense extends ExpenseEvent {
  final Expense expense;
  const SaveExpense(this.expense);
  @override
  List<Object> get props => [expense];
}

class DeleteExpense extends ExpenseEvent {
  final String id;
  const DeleteExpense(this.id);
  @override
  List<Object> get props => [id];
}

class ExpenseState extends Equatable {
  final List<Expense> expenses;
  final String? error;

  /// Set after a save or delete is stored; [seq] changes with every
  /// result so the page shows each one once.
  final String? message;
  final int seq;

  const ExpenseState(
      {this.expenses = const [], this.error, this.message, this.seq = 0});

  /// Total spent between [from] (inclusive) and [to] (exclusive).
  double totalBetween(DateTime from, DateTime to) => expenses
      .where((e) => !e.date.isBefore(from) && e.date.isBefore(to))
      .fold(0.0, (s, e) => s + e.amount);

  @override
  List<Object?> get props => [expenses, error, message, seq];
}

class ExpenseBloc extends Bloc<ExpenseEvent, ExpenseState> {
  final GetExpensesUseCase getExpensesUseCase;
  final SaveExpenseUseCase saveExpenseUseCase;
  final DeleteExpenseUseCase deleteExpenseUseCase;

  ExpenseBloc({
    required this.getExpensesUseCase,
    required this.saveExpenseUseCase,
    required this.deleteExpenseUseCase,
  }) : super(const ExpenseState()) {
    on<LoadExpenses>((event, emit) async {
      final result = await getExpensesUseCase(NoParams());
      result.fold(
        (f) => emit(ExpenseState(
            expenses: state.expenses, error: f.message, seq: state.seq + 1)),
        (list) => emit(ExpenseState(expenses: list, seq: state.seq)),
      );
    });
    on<SaveExpense>((event, emit) => _commit(
        emit, saveExpenseUseCase(event.expense), 'Pengeluaran tersimpan'));
    on<DeleteExpense>((event, emit) =>
        _commit(emit, deleteExpenseUseCase(event.id), 'Pengeluaran dihapus'));
  }

  /// Reports success only after the repository has stored the change.
  Future<void> _commit(Emitter<ExpenseState> emit,
      Future<Either<Failure, void>> op, String successMessage) async {
    final result = await op;
    final failure = result.fold((f) => f, (_) => null);
    if (failure != null) {
      emit(ExpenseState(
          expenses: state.expenses,
          error: failure.message,
          seq: state.seq + 1));
      return;
    }
    final list = await getExpensesUseCase(NoParams());
    emit(list.fold(
      (f) => ExpenseState(
          expenses: state.expenses, error: f.message, seq: state.seq + 1),
      (l) => ExpenseState(
          expenses: l, message: successMessage, seq: state.seq + 1),
    ));
  }
}
