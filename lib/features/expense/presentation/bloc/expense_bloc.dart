import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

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

  const ExpenseState({this.expenses = const [], this.error});

  /// Total spent between [from] (inclusive) and [to] (exclusive).
  double totalBetween(DateTime from, DateTime to) => expenses
      .where((e) => !e.date.isBefore(from) && e.date.isBefore(to))
      .fold(0.0, (s, e) => s + e.amount);

  @override
  List<Object?> get props => [expenses, error];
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
        (f) => emit(ExpenseState(expenses: state.expenses, error: f.message)),
        (list) => emit(ExpenseState(expenses: list)),
      );
    });
    on<SaveExpense>((event, emit) async {
      final result = await saveExpenseUseCase(event.expense);
      result.fold(
        (f) => emit(ExpenseState(expenses: state.expenses, error: f.message)),
        (_) => add(LoadExpenses()),
      );
    });
    on<DeleteExpense>((event, emit) async {
      final result = await deleteExpenseUseCase(event.id);
      result.fold(
        (f) => emit(ExpenseState(expenses: state.expenses, error: f.message)),
        (_) => add(LoadExpenses()),
      );
    });
  }
}
