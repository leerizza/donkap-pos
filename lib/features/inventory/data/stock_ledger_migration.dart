import '../../../core/data/hive_database.dart';
import '../../../core/data/operation_journal.dart';
import '../domain/entities/stock_movement.dart';
import 'stock_ledger.dart';

/// Starts the stock ledger for products that have none yet (data from
/// before the ledger existed, or restored from an older backup).
///
/// Past movements are not reconstructed: the current stock becomes one
/// documented opening balance dated now. Safe to run at every start.
class StockLedgerMigration {
  static const reason = 'Saldo awal saat riwayat stok mulai dicatat';

  static Future<int> run(OperationJournal journal) => journal.run(() async {
        await journal.applyPending();
        final withHistory = HiveDatabase.stockMovementBox.values
            .map((m) => m.productId)
            .toSet();
        final now = DateTime.now();
        final writes = <JournalWrite>[
          for (final p in HiveDatabase.productBox.values)
            if (p.trackStock && p.stock != 0 && !withHistory.contains(p.id))
              StockLedger.entry(
                referenceId: 'ledger-start',
                productId: p.id,
                productName: p.name,
                type: StockMovementType.opening,
                previousStock: 0,
                resultingStock: p.stock,
                at: now,
                reason: reason,
                unitCost: p.costPrice,
              ),
        ];
        if (writes.isEmpty) return 0;
        await journal.commit('ledger-start-${now.millisecondsSinceEpoch}',
            'ledger_start', writes);
        return writes.length;
      });
}
