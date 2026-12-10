import 'package:fpdart/fpdart.dart';

import '../../../../core/data/hive_database.dart';
import '../../../../core/data/operation_journal.dart';
import '../../../../core/error/failure.dart';
import '../../../debt/data/models/debt_model.dart';
import '../../../inventory/data/stock_ledger.dart';
import '../../../inventory/domain/entities/stock_movement.dart';
import '../../../product/data/models/product_model.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/repositories/void_sale_repository.dart';
import '../models/transaction_model.dart';

class VoidSaleRepositoryImpl implements VoidSaleRepository {
  final OperationJournal journal;
  VoidSaleRepositoryImpl(this.journal);

  @override
  Future<Either<Failure, VoidSaleResult>> voidSale(
      String transactionId, String reason) {
    return journal.run(() async {
      try {
        await journal.applyPending();
        final tx = HiveDatabase.transactionBox.get(transactionId);
        if (tx == null) {
          return const Left(ValidationFailure('Transaksi tidak ditemukan.'));
        }
        if (tx.isVoided) {
          return const Left(
              ValidationFailure('Transaksi ini sudah dibatalkan sebelumnya.'));
        }

        // Stock goes back only where the sale took it. Legacy sales (null)
        // deducted whenever the product existed; restore those if the
        // product is tracked now.
        final restored = <String, int>{};
        for (final item in tx.items) {
          final product = HiveDatabase.productBox.get(item.productId);
          if (product == null) continue;
          final deducted = item.stockDeducted ?? product.trackStock;
          if (!deducted) continue;
          restored.update(item.productId, (q) => q + item.quantity,
              ifAbsent: () => item.quantity);
        }

        final debts = HiveDatabase.debtBox.values
            .where((d) => d.transactionId == tx.id && !d.isCancelled)
            .toList();
        final repaid = debts.fold(0.0, (s, d) => s + d.paid);
        final refund =
            tx.paymentMethod == PaymentMethod.kasbon ? repaid : tx.totalAmount;
        final now = DateTime.now();

        final voided = TransactionModel.fromEntity(tx.copyWith(
            voidedAt: now, voidReason: reason, refundAmount: refund));
        final writes = <JournalWrite>[
          JournalWrite(HiveDatabase.transactionBoxName, tx.id, voided),
          for (final e in restored.entries) ...() {
            final p = HiveDatabase.productBox.get(e.key)!;
            return [
              JournalWrite(HiveDatabase.productBoxName, e.key,
                  ProductModel.fromEntity(p.copyWith(stock: p.stock + e.value))),
              StockLedger.entry(
                referenceId: 'void-${tx.id}',
                productId: p.id,
                productName: p.name,
                type: StockMovementType.saleReversal,
                previousStock: p.stock,
                resultingStock: p.stock + e.value,
                at: now,
                reason: '${tx.invoiceNumber}: $reason',
                unitCost: tx.items
                    .where((i) => i.productId == p.id)
                    .first
                    .costPrice,
              ),
            ];
          }(),
          for (final d in debts)
            JournalWrite(HiveDatabase.debtBoxName, d.id,
                DebtModel.fromEntity(d.copyWith(cancelledAt: now))),
        ];
        await journal.commit('void-${tx.id}', 'void', writes);
        return Right(VoidSaleResult(voided, refund, restored));
      } catch (e) {
        return Left(CacheFailure('Pembatalan gagal disimpan: $e'));
      }
    });
  }
}
