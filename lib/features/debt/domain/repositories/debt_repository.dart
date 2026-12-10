import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../entities/debt.dart';

abstract class DebtRepository {
  Future<Either<Failure, List<Debt>>> getDebts();
  Future<Either<Failure, void>> saveDebts(List<Debt> debts);
  Future<Either<Failure, void>> deleteDebts(List<String> ids);
}
