import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/data/operation_journal.dart';
import '../../../inventory/data/stock_ledger.dart';
import '../../../inventory/domain/entities/stock_movement.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/product_repository.dart';
import '../models/product_model.dart';

class ProductRepositoryImpl implements ProductRepository {
  final OperationJournal journal;
  ProductRepositoryImpl(this.journal);

  @override
  Future<Either<Failure, List<Product>>> getProducts() async {
    try {
      final box = HiveDatabase.productBox;
      final products = box.values.toList();
      return Right(products);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Product>> getProductByBarcode(String barcode) async {
    try {
      final box = HiveDatabase.productBox;
      final all = box.values.toList();
      final product = all.where((p) => p.barcode == barcode).firstOrNull ??
          all.where((p) => p.quantityForBarcode(barcode) != null).firstOrNull;
      if (product == null) return const Left(CacheFailure('Product not found'));
      return Right(product);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addProduct(Product product) =>
      _save(product, 'Produk baru');

  @override
  Future<Either<Failure, void>> updateProduct(Product product) =>
      _save(product, 'Diubah di form produk');

  Future<Either<Failure, void>> _save(Product product, String reason) {
    return journal.run(() async {
      try {
        await journal.applyPending();
        final opId = 'product-${const Uuid().v4()}';
        await journal.commit(opId, 'product_save',
            productWrites(product, opId, reason, DateTime.now()));
        return const Right(null);
      } catch (e) {
        return Left(CacheFailure('Produk gagal disimpan: $e'));
      }
    });
  }

  /// Queued behind running sales and purchases, which would otherwise
  /// write the product back after it was deleted.
  @override
  Future<Either<Failure, void>> deleteProduct(String id) {
    return journal.run(() async {
      try {
        await journal.applyPending();
        await HiveDatabase.productBox.delete(id);
        return const Right(null);
      } catch (e) {
        return Left(CacheFailure('Produk gagal dihapus: $e'));
      }
    });
  }
}

/// The product and, when tracked stock changes, its ledger entry — for one
/// journal record. Stock first counted (new product, or tracking switched
/// on) is an opening balance; a later change is an adjustment. Compares
/// with the stored product, so run inside `journal.run`.
List<JournalWrite> productWrites(
    Product product, String opId, String reason, DateTime at) {
  final old = HiveDatabase.productBox.get(product.id);
  final wasTracked = old?.trackStock ?? false;
  final before = wasTracked ? old!.stock : 0;
  final opening = product.trackStock && !wasTracked;
  final changed = product.trackStock &&
      (opening ? product.stock != 0 : product.stock != before);
  return [
    JournalWrite(HiveDatabase.productBoxName, product.id,
        ProductModel.fromEntity(product)),
    if (changed)
      StockLedger.entry(
        referenceId: opId,
        productId: product.id,
        productName: product.name,
        type:
            opening ? StockMovementType.opening : StockMovementType.adjustment,
        previousStock: before,
        resultingStock: product.stock,
        at: at,
        reason: reason,
        unitCost: product.costPrice,
      ),
  ];
}
