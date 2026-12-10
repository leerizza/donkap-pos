import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/data/hive_database.dart';
import '../../../../core/error/failure.dart';
import '../../domain/cash_session.dart';
import '../models/cash_session_model.dart';

/// Every change rewrites one session record in one box: no journal needed.
class CashRepository {
  List<CashSession> all() => HiveDatabase.cashSessionBox.values.toList()
    ..sort((a, b) => b.openedAt.compareTo(a.openedAt));

  CashSession? get open =>
      HiveDatabase.cashSessionBox.values.where((s) => s.isOpen).firstOrNull;

  Future<Either<Failure, CashSession>> openShift(
      double openingBalance, DateTime at) async {
    if (open != null) {
      return const Left(ValidationFailure('Kasir sudah dibuka.'));
    }
    if (openingBalance < 0) {
      return const Left(ValidationFailure('Saldo awal tidak boleh minus.'));
    }
    return _put(CashSession(
        id: const Uuid().v4(), openedAt: at, openingBalance: openingBalance));
  }

  Future<Either<Failure, CashSession>> addEntry(
      String sessionId, CashEntry entry) async {
    final s = HiveDatabase.cashSessionBox.get(sessionId);
    if (s == null || !s.isOpen) {
      return const Left(ValidationFailure('Kasir belum dibuka.'));
    }
    if (entry.amount <= 0) {
      return const Left(ValidationFailure('Jumlah harus lebih dari 0.'));
    }
    if (s.entries.any((e) => e.id == entry.id)) return Right(s);
    return _put(CashSession(
      id: s.id,
      openedAt: s.openedAt,
      openingBalance: s.openingBalance,
      entries: [...s.entries, entry],
    ));
  }

  Future<Either<Failure, CashSession>> closeShift(String sessionId,
      {required double counted,
      required CashSummary summary,
      required DateTime at,
      String note = ''}) async {
    final s = HiveDatabase.cashSessionBox.get(sessionId);
    if (s == null) return const Left(ValidationFailure('Sesi tidak ada.'));
    if (!s.isOpen) return Right(s);
    if (counted < 0) {
      return const Left(ValidationFailure('Uang di laci tidak boleh minus.'));
    }
    return _put(CashSession(
      id: s.id,
      openedAt: s.openedAt,
      openingBalance: s.openingBalance,
      entries: s.entries,
      closedAt: at,
      countedCash: counted,
      closingNote: note,
      closedSummary: summary,
    ));
  }

  Future<Either<Failure, CashSession>> _put(CashSession s) async {
    try {
      final m = CashSessionModel.fromEntity(s);
      await HiveDatabase.cashSessionBox.put(m.id, m);
      return Right(m);
    } catch (e) {
      return Left(CacheFailure('Kas gagal disimpan: $e'));
    }
  }
}
