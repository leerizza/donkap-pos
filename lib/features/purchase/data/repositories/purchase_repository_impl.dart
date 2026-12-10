import 'package:fpdart/fpdart.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/data/operation_journal.dart';
import '../../../../core/error/failure.dart';
import '../../../product/data/models/product_model.dart';
import '../../domain/entities/purchase.dart';
import '../../domain/repositories/purchase_repository.dart';
import '../models/purchase_model.dart';

class PurchaseRepositoryImpl implements PurchaseRepository {
  final OperationJournal journal;
  PurchaseRepositoryImpl(this.journal);

  @override
  Future<Either<Failure, List<Purchase>>> getPurchases() async {
    try {
      final list = HiveDatabase.purchaseBox.values.toList()
        ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      return Right(list);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> commitPurchase(Purchase purchase) {
    return journal.run(() async {
      try {
        await journal.applyPending();
        if (HiveDatabase.purchaseBox.containsKey(purchase.id)) {
          return const Right(null);
        }
        final qty = <String, int>{};
        final cost = <String, double>{};
        for (final i in purchase.items) {
          qty.update(i.productId, (q) => q + i.quantity,
              ifAbsent: () => i.quantity);
          if (i.unitCost > 0) cost[i.productId] = i.unitCost;
        }
        final writes = <JournalWrite>[
          JournalWrite(HiveDatabase.purchaseBoxName, purchase.id,
              PurchaseModel.fromEntity(purchase)),
        ];
        for (final e in qty.entries) {
          final p = HiveDatabase.productBox.get(e.key);
          if (p == null) {
            final name = purchase.items
                .firstWhere((i) => i.productId == e.key)
                .productName;
            return Left(
                ValidationFailure('$name sudah dihapus dari daftar produk.'));
          }
          // Buying stock for an untracked product starts tracking it; the
          // purchase form tells the user before saving.
          writes.add(JournalWrite(
            HiveDatabase.productBoxName,
            p.id,
            ProductModel.fromEntity(p.copyWith(
              stock: (p.trackStock ? p.stock : 0) + e.value,
              trackStock: true,
              costPrice: cost[p.id] ?? p.costPrice,
            )),
          ));
        }
        await journal.commit('purchase-${purchase.id}', 'purchase', writes);
        return const Right(null);
      } catch (e) {
        return Left(CacheFailure('Pembelian gagal disimpan: $e'));
      }
    });
  }
}
