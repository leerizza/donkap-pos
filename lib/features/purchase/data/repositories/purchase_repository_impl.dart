import 'package:fpdart/fpdart.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/data/operation_journal.dart';
import '../../../../core/error/failure.dart';
import '../../../inventory/data/stock_ledger.dart';
import '../../../inventory/domain/entities/stock_movement.dart';
import '../../../product/data/models/product_model.dart';
import '../../../supplier/data/supplier_directory.dart';
import '../../domain/average_cost.dart';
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
  Future<Either<Failure, void>> commitPurchase(Purchase input) {
    return journal.run(() async {
      try {
        await journal.applyPending();
        if (HiveDatabase.purchaseBox.containsKey(input.id)) {
          return const Right(null);
        }
        final (purchase, supplierWrites) = SupplierDirectory.resolve(input);
        final qty = <String, int>{};
        final spent = <String, double>{};
        final costedQty = <String, int>{};
        for (final i in purchase.items) {
          qty.update(i.productId, (q) => q + i.quantity,
              ifAbsent: () => i.quantity);
          if (i.unitCost > 0) {
            spent.update(i.productId, (v) => v + i.unitCost * i.quantity,
                ifAbsent: () => i.unitCost * i.quantity);
            costedQty.update(i.productId, (q) => q + i.quantity,
                ifAbsent: () => i.quantity);
          }
        }
        final writes = <JournalWrite>[
          JournalWrite(HiveDatabase.purchaseBoxName, purchase.id,
              PurchaseModel.fromEntity(purchase)),
          ...supplierWrites,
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
          if (purchase.items.any(
              (i) => i.productId == p.id && i.priceBasis != p.priceBasis)) {
            return Left(ValidationFailure(
                'Cara jual ${p.name} baru diubah. Hapus dari daftar lalu tambahkan lagi.'));
          }
          // Buying stock for an untracked product starts tracking it from 0;
          // the purchase form tells the user before saving.
          final before = p.trackStock ? p.stock : 0;
          final unitCost = costedQty.containsKey(p.id)
              ? spent[p.id]! / costedQty[p.id]!
              : 0.0;
          writes.add(JournalWrite(
            HiveDatabase.productBoxName,
            p.id,
            ProductModel.fromEntity(p.copyWith(
              stock: before + e.value,
              trackStock: true,
              costPrice: AverageCost.after(
                stockBefore: before,
                costBefore: p.costPrice,
                quantity: costedQty[p.id] ?? 0,
                unitCost: unitCost,
              ),
            )),
          ));
          writes.add(StockLedger.entry(
            referenceId: 'purchase-${purchase.id}',
            productId: p.id,
            productName: p.name,
            type: StockMovementType.purchase,
            previousStock: before,
            resultingStock: before + e.value,
            at: purchase.createdAt,
            reason: purchase.supplier.isEmpty
                ? 'Barang masuk'
                : 'Dari ${purchase.supplier}',
            unitCost: unitCost,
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
