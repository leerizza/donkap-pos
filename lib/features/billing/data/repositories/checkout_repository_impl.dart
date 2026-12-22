import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/data/hive_database.dart';
import '../../../../core/data/operation_journal.dart';
import '../../../../core/error/failure.dart';
import '../../../debt/data/models/debt_model.dart';
import '../../../inventory/data/stock_ledger.dart';
import '../../../inventory/domain/entities/stock_movement.dart';
import '../../../product/data/models/product_model.dart';
import '../../../product/domain/stock_rules.dart';
import '../../../transaction/data/models/transaction_item_model.dart';
import '../../../transaction/data/models/transaction_model.dart';
import '../../../transaction/domain/entities/transaction.dart';
import '../../domain/entities/checkout_request.dart';
import '../../domain/repositories/checkout_repository.dart';

class CheckoutRepositoryImpl implements CheckoutRepository {
  static const invoiceCounterKey = 'invoice_counter';
  final OperationJournal journal;

  CheckoutRepositoryImpl(this.journal);

  @override
  Future<Either<Failure, Transaction>> commitSale(CheckoutRequest r) {
    return journal.run(() async {
      try {
        await journal.applyPending();
        final existing = HiveDatabase.transactionBox.get(r.operationId);
        if (existing != null) return Right(existing);

        // Merge repeated lines of the same product before checking stock.
        final qtyById = <String, int>{};
        for (final l in r.lines) {
          qtyById.update(l.productId, (q) => q + l.quantity,
              ifAbsent: () => l.quantity);
        }
        final products = <String, ProductModel>{};
        for (final id in qtyById.keys) {
          final p = HiveDatabase.productBox.get(id);
          if (p == null) {
            final name =
                r.lines.firstWhere((l) => l.productId == id).productName;
            return Left(
                ValidationFailure('$name sudah dihapus dari daftar produk.'));
          }
          if (r.lines
              .any((l) => l.productId == id && l.priceBasis != p.priceBasis)) {
            return Left(ValidationFailure(
                'Cara jual ${p.name} baru diubah. Hapus dari keranjang lalu masukkan lagi.'));
          }
          final problem = StockRules.sellProblem(p, qtyById[id]!);
          if (problem != null) return Left(ValidationFailure(problem));
          products[id] = p;
        }

        final counter =
            (HiveDatabase.settingsBox.get(invoiceCounterKey) as int? ?? 0) + 1;
        final tx = TransactionModel(
          id: r.operationId,
          createdAtMs: r.createdAt.millisecondsSinceEpoch,
          itemModels: [
            for (final l in r.lines)
              TransactionItemModel(
                productId: l.productId,
                productName: l.productName,
                price: l.unitPrice,
                quantity: l.quantity,
                total: l.total,
                costPrice: products[l.productId]!.costPrice,
                stockDeducted: products[l.productId]!.trackStock,
                priceBasis: products[l.productId]!.priceBasis,
              ),
          ],
          totalAmount: r.total,
          invoiceNumberRaw: 'INV-${counter.toString().padLeft(4, '0')}',
          paymentMethodRaw: r.paymentMethod.name,
          cashReceivedRaw:
              r.paymentMethod == PaymentMethod.cash ? r.cashReceived : 0,
          discountAmountRaw: r.discountAmount,
          customerNameRaw: r.paymentMethod == PaymentMethod.kasbon
              ? r.customerName.trim()
              : '',
        );

        final writes = <JournalWrite>[
          JournalWrite(HiveDatabase.transactionBoxName, tx.id, tx),
          for (final p in products.values)
            if (p.trackStock) ...[
              JournalWrite(
                HiveDatabase.productBoxName,
                p.id,
                ProductModel.fromEntity(
                    p.copyWith(stock: p.stock - qtyById[p.id]!)),
              ),
              StockLedger.entry(
                referenceId: tx.id,
                productId: p.id,
                productName: p.name,
                type: StockMovementType.sale,
                previousStock: p.stock,
                resultingStock: p.stock - qtyById[p.id]!,
                at: r.createdAt,
                reason: tx.invoiceNumber,
                unitCost: p.costPrice,
              ),
            ],
          if (r.paymentMethod == PaymentMethod.kasbon)
            JournalWrite(
              HiveDatabase.debtBoxName,
              'debt-${tx.id}',
              DebtModel(
                id: 'debt-${tx.id}',
                customerName: r.customerName.trim(),
                phone: r.customerPhone.trim(),
                amount: tx.totalAmount,
                note: 'Belanja ${tx.invoiceNumber}',
                createdAtMs: tx.createdAtMs,
                transactionId: tx.id,
              ),
            ),
          JournalWrite(
              HiveDatabase.settingsBoxName, invoiceCounterKey, counter),
        ];
        await journal.commit(tx.id, 'sale', writes);
        return Right(tx);
      } catch (e) {
        return Left(CacheFailure('Transaksi gagal disimpan: $e'));
      }
    });
  }

  static String newOperationId() => const Uuid().v4();
}
