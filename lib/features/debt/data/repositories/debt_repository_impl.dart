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
  Future<Either<Failure, void>> cancelManualDebt(String id, DateTime at) async {
    try {
      final d = HiveDatabase.debtBox.get(id);
      if (d == null) {
        return const Left(ValidationFailure('Kasbon tidak ditemukan.'));
      }
      if (d.isCancelled) {
        return const Left(ValidationFailure('Kasbon ini sudah dibatalkan.'));
      }
      if (d.transactionId.isNotEmpty) {
        return const Left(ValidationFailure(
            'Kasbon dari penjualan dibatalkan lewat batal transaksi.'));
      }
      // Payments already count in kas harian and the report; cancelling
      // would rewrite closed shifts.
      if (d.payments.isNotEmpty) {
        return const Left(ValidationFailure(
            'Kasbon yang sudah dicicil tidak bisa dibatalkan.'));
      }
      await HiveDatabase.debtBox
          .put(id, DebtModel.fromEntity(d.copyWith(cancelledAt: at)));
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }
}
