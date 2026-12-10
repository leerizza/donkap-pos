import '../../../core/data/hive_database.dart';
import '../../../core/data/operation_journal.dart';
import '../domain/entities/stock_movement.dart';
import 'models/stock_movement_model.dart';

/// Builds the ledger entry for a stock change, as a journal write that goes
/// into the same record as the product write. See docs/INVENTORY.md.
class StockLedger {
  static JournalWrite entry({
    required String referenceId,
    required String productId,
    required String productName,
    required StockMovementType type,
    required int previousStock,
    required int resultingStock,
    required DateTime at,
    String reason = '',
    double unitCost = 0,
  }) {
    final id = StockMovement.idFor(referenceId, productId);
    return JournalWrite(
      HiveDatabase.stockMovementBoxName,
      id,
      StockMovementModel(
        id: id,
        productId: productId,
        productName: productName,
        typeRaw: type.name,
        delta: resultingStock - previousStock,
        previousStock: previousStock,
        resultingStock: resultingStock,
        referenceId: referenceId,
        createdAtMs: at.millisecondsSinceEpoch,
        reason: reason,
        unitCost: unitCost,
      ),
    );
  }

  /// Newest first.
  static List<StockMovement> forProduct(String productId) =>
      HiveDatabase.stockMovementBox.values
          .where((m) => m.productId == productId)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}
