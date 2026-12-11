import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../entities/debt.dart';

abstract class DebtRepository {
  Future<Either<Failure, List<Debt>>> getDebts();

  /// Records a new manual kasbon.
  Future<Either<Failure, void>> addDebt(Debt debt);

  /// Spreads [amount] over the customer's oldest unpaid entries, read from
  /// storage (never from screen state), in one journal commit.
  Future<Either<Failure, void>> payCustomerDebt(
      String customerName, double amount,
      {String note = '', required DateTime at});

  /// Cancels a manual kasbon that has no payments yet. The entry is kept
  /// (never deleted) so cash and report history stay unchanged.
  Future<Either<Failure, void>> cancelManualDebt(String id, DateTime at);
}
