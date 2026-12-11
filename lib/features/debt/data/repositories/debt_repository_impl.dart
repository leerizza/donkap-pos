import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/data/operation_journal.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/debt.dart';
import '../../domain/repositories/debt_repository.dart';
import '../models/debt_model.dart';

class DebtRepositoryImpl implements DebtRepository {
  final OperationJournal journal;
  DebtRepositoryImpl(this.journal);

  @override
  Future<Either<Failure, List<Debt>>> getDebts() async {
    try {
      return Right(HiveDatabase.debtBox.values.toList());
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addDebt(Debt debt) {
    return journal.run(() async {
      try {
        if (HiveDatabase.debtBox.containsKey(debt.id)) return const Right(null);
        await HiveDatabase.debtBox.put(debt.id, DebtModel.fromEntity(debt));
        return const Right(null);
      } catch (e) {
        return Left(CacheFailure('Kasbon gagal disimpan: $e'));
      }
    });
  }

  @override
  Future<Either<Failure, void>> payCustomerDebt(
      String customerName, double amount,
      {String note = '', required DateTime at}) {
    return journal.run(() async {
      try {
        await journal.applyPending();
        if (amount <= 0) {
          return const Left(ValidationFailure('Jumlah bayar tidak valid.'));
        }
        final updated = CustomerDebt.allocatePayment(
          HiveDatabase.debtBox.values.toList(),
          customerName: customerName,
          amount: amount,
          paidAt: at,
          newId: () => const Uuid().v4(),
          note: note,
        );
        if (updated.isEmpty) {
          return const Left(
              ValidationFailure('Tidak ada kasbon yang belum lunas.'));
        }
        await journal
            .commit('debt-payment-${const Uuid().v4()}', 'debt_payment', [
          for (final d in updated)
            JournalWrite(
                HiveDatabase.debtBoxName, d.id, DebtModel.fromEntity(d)),
        ]);
        return const Right(null);
      } catch (e) {
        return Left(CacheFailure('Pembayaran gagal disimpan: $e'));
      }
    });
  }

  @override
  Future<Either<Failure, void>> cancelManualDebt(String id, DateTime at) {
    return journal.run(() async {
      try {
        await journal.applyPending();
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
        // would rewrite them.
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
    });
  }
}
