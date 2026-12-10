import 'package:fpdart/fpdart.dart';

import '../../../../core/data/hive_database.dart';
import '../../../../core/data/operation_journal.dart';
import '../../../../core/error/failure.dart';
import '../../../inventory/data/stock_ledger.dart';
import '../../../inventory/domain/entities/stock_movement.dart';
import '../../../product/data/models/product_model.dart';
import '../../domain/entities/stock_adjustment.dart';
import '../../domain/repositories/stock_adjustment_repository.dart';
import '../models/stock_adjustment_model.dart';

class StockAdjustmentRepositoryImpl implements StockAdjustmentRepository {
  final OperationJournal journal;
  StockAdjustmentRepositoryImpl(this.journal);

  static StockMovementType movementType(StockAdjustmentReason r) => switch (r) {
        StockAdjustmentReason.damaged => StockMovementType.damaged,
        StockAdjustmentReason.expired => StockMovementType.expired,
        StockAdjustmentReason.returnToSupplier =>
          StockMovementType.purchaseReturn,
        _ => StockMovementType.adjustment,
      };

  @override
  Future<Either<Failure, List<StockAdjustment>>> getAdjustments() async {
    try {
      final adjustments = HiveDatabase.stockAdjustmentBox.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return Right(adjustments);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, StockAdjustment>> commitStockChange(
      StockChangeRequest r) {
    return journal.run(() async {
      try {
        await journal.applyPending();
        final done = HiveDatabase.stockAdjustmentBox.get(r.operationId);
        if (done != null) return Right(done);

        final p = HiveDatabase.productBox.get(r.productId);
        if (p == null) {
          return const Left(
              ValidationFailure('Produk sudah dihapus dari daftar produk.'));
        }
        // An untracked product starts counting from this change.
        final before = p.trackStock ? p.stock : 0;
        final after = r.setCount ? r.quantity : before + r.quantity;
        if (after < 0) {
          return const Left(ValidationFailure('Stok tidak boleh minus.'));
        }
        if (after == before && p.trackStock) {
          return const Left(
              ValidationFailure('Jumlah stok sama, tidak ada perubahan.'));
        }

        final adjustment = StockAdjustmentModel(
          id: r.operationId,
          productId: p.id,
          productName: p.name,
          previousStock: before,
          newStock: after,
          reasonRaw: r.reason.name,
          note: r.note,
          createdAtMs: r.at.millisecondsSinceEpoch,
        );
        await journal.commit(r.operationId, 'stock_change', [
          JournalWrite(
              HiveDatabase.stockAdjustmentBoxName, adjustment.id, adjustment),
          JournalWrite(
              HiveDatabase.productBoxName,
              p.id,
              ProductModel.fromEntity(
                  p.copyWith(stock: after, trackStock: true))),
          StockLedger.entry(
            referenceId: r.operationId,
            productId: p.id,
            productName: p.name,
            type: p.trackStock
                ? movementType(r.reason)
                : StockMovementType.opening,
            previousStock: before,
            resultingStock: after,
            at: r.at,
            reason: r.note,
            unitCost: p.costPrice,
          ),
        ]);
        return Right(adjustment);
      } catch (e) {
        return Left(CacheFailure('Perubahan stok gagal disimpan: $e'));
      }
    });
  }
}
