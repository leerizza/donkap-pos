import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/debt.dart';
import '../repositories/debt_repository.dart';

class GetDebtsUseCase implements UseCase<List<Debt>, NoParams> {
  final DebtRepository repository;
  GetDebtsUseCase(this.repository);

  @override
  Future<Either<Failure, List<Debt>>> call(NoParams params) =>
      repository.getDebts();
}

class SaveDebtsUseCase implements UseCase<void, List<Debt>> {
  final DebtRepository repository;
  SaveDebtsUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(List<Debt> params) =>
      repository.saveDebts(params);
}

class CancelDebtUseCase implements UseCase<void, String> {
  final DebtRepository repository;
  CancelDebtUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(String id) =>
      repository.cancelManualDebt(id, DateTime.now());
}
