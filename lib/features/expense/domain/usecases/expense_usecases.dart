import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/expense.dart';
import '../repositories/expense_repository.dart';

class GetExpensesUseCase implements UseCase<List<Expense>, NoParams> {
  final ExpenseRepository repository;
  GetExpensesUseCase(this.repository);

  @override
  Future<Either<Failure, List<Expense>>> call(NoParams params) =>
      repository.getExpenses();
}

class SaveExpenseUseCase implements UseCase<void, Expense> {
  final ExpenseRepository repository;
  SaveExpenseUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(Expense params) =>
      repository.saveExpense(params);
}

class DeleteExpenseUseCase implements UseCase<void, String> {
  final ExpenseRepository repository;
  DeleteExpenseUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(String params) =>
      repository.deleteExpense(params);
}
