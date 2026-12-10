import 'package:uuid/uuid.dart';

import '../../../core/data/hive_database.dart';
import '../../../core/data/operation_journal.dart';
import '../../purchase/data/models/purchase_model.dart';
import '../../purchase/domain/entities/purchase.dart';
import '../domain/entities/supplier.dart';
import 'models/supplier_model.dart';

/// Links purchases to supplier records.
class SupplierDirectory {
  static SupplierModel? byName(String name) {
    final key = Supplier.normalize(name);
    if (key.isEmpty) return null;
    return HiveDatabase.supplierBox.values
        .where((s) => Supplier.normalize(s.name) == key)
        .firstOrNull;
  }

  /// The purchase with its supplier id set, plus the write that creates the
  /// supplier when the typed name is new. Goes into the purchase's journal
  /// record.
  static (Purchase, List<JournalWrite>) resolve(Purchase p) {
    if (p.supplierId.isNotEmpty || p.supplier.trim().isEmpty) return (p, []);
    final existing = byName(p.supplier);
    if (existing != null) {
      return (p.withSupplier(existing.id, existing.name), []);
    }
    final created = SupplierModel(
      id: 'sup-${const Uuid().v4()}',
      name: p.supplier.trim(),
      createdAtMs: p.createdAt.millisecondsSinceEpoch,
    );
    return (
      p.withSupplier(created.id, created.name),
      [JournalWrite(HiveDatabase.supplierBoxName, created.id, created)],
    );
  }
}

/// Turns supplier names typed on older purchases into supplier records and
/// links those purchases. The typed name stays on each purchase. Safe to run
/// at every start.
class SupplierMigration {
  static Future<int> run(OperationJournal journal) => journal.run(() async {
        await journal.applyPending();
        final legacy = HiveDatabase.purchaseBox.values
            .where((p) => p.supplierId.isEmpty && p.supplier.trim().isNotEmpty)
            .toList()
          ..sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
        if (legacy.isEmpty) return 0;

        final created = <String, SupplierModel>{};
        final writes = <JournalWrite>[];
        for (final p in legacy) {
          final key = Supplier.normalize(p.supplier);
          final s = SupplierDirectory.byName(p.supplier) ??
              created.putIfAbsent(
                  key,
                  () => SupplierModel(
                        id: 'sup-${const Uuid().v4()}',
                        name: p.supplier.trim(),
                        createdAtMs: p.createdAtMs,
                      ));
          writes.add(JournalWrite(HiveDatabase.purchaseBoxName, p.id,
              PurchaseModel.fromEntity(p.withSupplier(s.id, p.supplier))));
        }
        for (final s in created.values) {
          writes.add(JournalWrite(HiveDatabase.supplierBoxName, s.id, s));
        }
        await journal.commit(
            'supplier-migration-${DateTime.now().millisecondsSinceEpoch}',
            'supplier_migration',
            writes);
        return created.length;
      });
}
