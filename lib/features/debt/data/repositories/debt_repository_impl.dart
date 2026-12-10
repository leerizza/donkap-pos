import 'package:fpdart/fpdart.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/debt.dart';
import '../../domain/repositories/debt_repository.dart';
import '../models/debt_model.dart';

class DebtRepositoryImpl implements DebtRepository {
  @override
  Future<Either<Failure, List<Debt>>> getDebts() async {
    try {
      return Right(HiveDatabase.debtBox.values.toList());
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> saveDebts(List<Debt> debts) async {
    try {
      await HiveDatabase.debtBox.putAll({
        for (final d in debts) d.id: DebtModel.fromEntity(d),
      });
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteDebts(List<String> ids) async {
    try {
      await HiveDatabase.debtBox.deleteAll(ids);
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }
}
