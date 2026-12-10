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

class DeleteDebtsUseCase implements UseCase<void, List<String>> {
  final DebtRepository repository;
  DeleteDebtsUseCase(this.repository);

  @override
  Future<Either<Failure, void>> call(List<String> params) =>
      repository.deleteDebts(params);
}
