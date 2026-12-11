import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../entities/debt.dart';

abstract class DebtRepository {
  Future<Either<Failure, List<Debt>>> getDebts();
  Future<Either<Failure, void>> saveDebts(List<Debt> debts);

  /// Cancels a manual kasbon that has no payments yet. The entry is kept
  /// (never deleted) so cash and report history stay unchanged.
  Future<Either<Failure, void>> cancelManualDebt(String id, DateTime at);
}
