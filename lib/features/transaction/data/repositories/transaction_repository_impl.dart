import 'package:fpdart/fpdart.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/repositories/transaction_repository.dart';

class TransactionRepositoryImpl implements TransactionRepository {
  @override
  Future<Either<Failure, List<Transaction>>> getTransactions() async {
    try {
      final models = HiveDatabase.transactionBox.values.toList();
      models.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      return Right(models);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }
}
