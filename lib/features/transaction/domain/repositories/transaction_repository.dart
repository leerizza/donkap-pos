import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../entities/transaction.dart';

/// Read-only: sales are written by CheckoutRepository and VoidSaleRepository
/// through the operation journal, and never deleted.
abstract class TransactionRepository {
  Future<Either<Failure, List<Transaction>>> getTransactions();
}
