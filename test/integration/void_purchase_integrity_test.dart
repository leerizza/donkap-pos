import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/core/data/operation_journal.dart';
import 'package:billing_app/features/billing/data/repositories/checkout_repository_impl.dart';
import 'package:billing_app/features/billing/domain/entities/checkout_request.dart';
import 'package:billing_app/features/debt/data/models/debt_model.dart';
import 'package:billing_app/features/product/data/models/product_model.dart';
import 'package:billing_app/features/purchase/data/repositories/purchase_repository_impl.dart';
import 'package:billing_app/features/purchase/domain/entities/purchase.dart';
import 'package:billing_app/features/transaction/data/models/transaction_item_model.dart';
import 'package:billing_app/features/transaction/data/models/transaction_model.dart';
import 'package:billing_app/features/transaction/data/repositories/void_sale_repository_impl.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/temp_hive.dart';

void main() {
  final db = TempHive();
  late OperationJournal journal;
  late VoidSaleRepositoryImpl voids;

  setUp(() async {
    await db.open();
    journal = OperationJournal();
    voids = VoidSaleRepositoryImpl(journal);
  });
  tearDown(() => db.dispose());

  int stockOf(String id) => HiveDatabase.productBox.get(id)!.stock;

  Future<void> sell(String op, int qty,
      {PaymentMethod method = PaymentMethod.cash}) async {
    final r = await CheckoutRepositoryImpl(journal).commitSale(CheckoutRequest(
      operationId: op,
      lines: [
        CheckoutLine(
            productId: 'a', productName: 'A', quantity: qty, unitPrice: 5000)
      ],
      discountAmount: 0,
      paymentMethod: method,
      cashReceived: 1e9,
      customerName: method == PaymentMethod.kasbon ? 'Bu Ani' : '',
      createdAt: DateTime(2026, 12, 1),
    ));
    expect(r.isRight(), isTrue);
  }

  group('Batal transaksi', () {
    test('stok kembali sekali saja walau dibatalkan berulang', () async {
      await TempHive.product('a', stock: 10);
      await sell('t1', 4);
      final first = await voids.voidSale('t1', 'Salah input');
      expect(first.getOrElse((f) => fail(f.message)).refundAmount, 20000);
      expect(stockOf('a'), 10);

      final again = await voids.voidSale('t1', 'Salah input');
      expect(
          again.getLeft().toNullable()!.message, contains('sudah dibatalkan'));
      expect(stockOf('a'), 10);
      final tx = HiveDatabase.transactionBox.get('t1')!;
      expect(tx.isVoided, isTrue);
      expect(tx.voidReason, 'Salah input');
      expect(tx.items.single.costPrice, 3000, reason: 'snapshot modal tetap');
    });

    test(
        'kasbon yang sudah dicicil: riwayat bayar tetap, uang cicilan dikembalikan',
        () async {
      await TempHive.product('a', stock: 10);
      await sell('t1', 2, method: PaymentMethod.kasbon);
      final debt = HiveDatabase.debtBox.values.single;
      await HiveDatabase.debtBox.put(
          debt.id,
          DebtModel.fromEntity(debt.copyWith(payments: [
            DebtPaymentModel(id: 'p1', amount: 4000, paidAtMs: 1),
          ])));

      final r = await voids.voidSale('t1', 'Barang dikembalikan');
      expect(r.getOrElse((f) => fail(f.message)).refundAmount, 4000);
      final after = HiveDatabase.debtBox.get(debt.id)!;
      expect(after.payments.single.amount, 4000);
      expect(after.isCancelled, isTrue);
      expect(after.remaining, 0);
    });

    test('transaksi lama (sebelum ada penanda stok) tetap mengembalikan stok',
        () async {
      await TempHive.product('a', stock: 6);
      await HiveDatabase.transactionBox.put(
          'old',
          TransactionModel(
            id: 'old',
            createdAtMs: 0,
            itemModels: const [
              TransactionItemModel(
                  productId: 'a',
                  productName: 'A',
                  price: 5000,
                  quantity: 2,
                  total: 10000),
            ],
            totalAmount: 10000,
          ));
      expect((await voids.voidSale('old', 'Salah input')).isRight(), isTrue);
      expect(stockOf('a'), 8);
    });

    test('produk tanpa hitung stok tidak ditambah saat batal', () async {
      await TempHive.product('a', stock: 0, track: false);
      await sell('t1', 3);
      await voids.voidSale('t1', 'Salah input');
      expect(stockOf('a'), 0);
    });

    test('produk berhenti dihitung setelah dijual: stok & riwayat tidak diubah',
        () async {
      final p = await TempHive.product('a', stock: 10);
      await sell('t1', 4);
      await HiveDatabase.productBox.put('a',
          ProductModel.fromEntity(p.copyWith(stock: 6, trackStock: false)));
      final movements = HiveDatabase.stockMovementBox.length;
      final r = await voids.voidSale('t1', 'Salah input');
      expect(r.getOrElse((f) => fail(f.message)).restoredStock, isEmpty);
      expect(stockOf('a'), 6);
      expect(HiveDatabase.stockMovementBox.length, movements);
      expect(HiveDatabase.transactionBox.get('t1')!.isVoided, isTrue);
    });
  });

  group('Barang masuk', () {
    Purchase purchase(String id, int qty, double cost) => Purchase(
          id: id,
          createdAt: DateTime(2026, 12, 1),
          items: [
            PurchaseItem(
                productId: 'a', productName: 'A', quantity: qty, unitCost: cost)
          ],
        );

    test(
        'stok bertambah, modal jadi rata-rata tertimbang, kirim ganda diabaikan',
        () async {
      await TempHive.product('a', stock: 5, cost: 3000);
      final repo = PurchaseRepositoryImpl(journal);
      expect((await repo.commitPurchase(purchase('b1', 10, 3200))).isRight(),
          isTrue);
      expect((await repo.commitPurchase(purchase('b1', 10, 3200))).isRight(),
          isTrue);
      expect(stockOf('a'), 15);
      // (5 × 3000 + 10 × 3200) / 15 = 3133,33 → 3133
      expect(HiveDatabase.productBox.get('a')!.costPrice, 3133);
      expect(HiveDatabase.purchaseBox.length, 1);
    });

    test('harga beli kosong tidak menghapus modal lama', () async {
      await TempHive.product('a', stock: 5, cost: 3000);
      await PurchaseRepositoryImpl(journal)
          .commitPurchase(purchase('b1', 1, 0));
      expect(HiveDatabase.productBox.get('a')!.costPrice, 3000);
    });

    test('pembelian untuk produk tanpa hitung stok mulai menghitung stok',
        () async {
      await TempHive.product('a', stock: 0, track: false);
      await PurchaseRepositoryImpl(journal)
          .commitPurchase(purchase('b1', 12, 0));
      final p = HiveDatabase.productBox.get('a')!;
      expect(p.trackStock, isTrue);
      expect(p.stock, 12);
    });

    test('mati saat menyimpan pembelian: dipulihkan saat dibuka lagi',
        () async {
      await TempHive.product('a', stock: 5);
      final failing = OperationJournal(target: (name) {
        if (name == HiveDatabase.productBoxName) throw StateError('mati');
        return HiveDatabase.boxByName(name);
      });
      final r = await PurchaseRepositoryImpl(failing)
          .commitPurchase(purchase('b1', 3, 0));
      expect(r.isLeft(), isTrue);
      await db.restart();
      await OperationJournal().recover();
      expect(HiveDatabase.productBox.get('a')!.stock, 8);
      expect(HiveDatabase.purchaseBox.length, 1);
    });
  });
}
