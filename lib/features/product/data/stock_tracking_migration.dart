import '../../../core/data/hive_database.dart';
import 'models/product_model.dart';

/// Gives every legacy product (saved before stock tracking existed) an
/// explicit tracking flag, once.
///
/// Old behaviour: stock was only enforced while it was above 0, and a
/// product at 0 could still be sold. To keep shops selling exactly as
/// before, legacy products with stock > 0 become tracked and products at 0
/// stay untracked. The count of untracked products is kept so the UI can
/// tell the owner to review them. See docs/DATA_MIGRATION.md.
class StockTrackingMigration {
  static const untrackedCountKey = 'migration_untracked_products';

  static Future<int> run() async {
    final box = HiveDatabase.productBox;
    final legacy = box.values.where((p) => p.trackStockRaw == null).toList();
    if (legacy.isEmpty) return 0;
    var untracked = 0;
    for (final p in legacy) {
      final track = p.stock > 0;
      if (!track) untracked++;
      await box.put(
          p.id, ProductModel.fromEntity(p.copyWith(trackStock: track)));
    }
    if (untracked > 0) {
      await HiveDatabase.settingsBox.put(untrackedCountKey, untracked);
    }
    return legacy.length;
  }
}
