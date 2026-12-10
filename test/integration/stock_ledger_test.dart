import 'package:billing_app/core/data/backup_codec.dart';
import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/core/data/operation_journal.dart';
import 'package:billing_app/core/utils/backup_service.dart';
import 'package:billing_app/features/billing/data/repositories/checkout_repository_impl.dart';
import 'package:billing_app/features/billing/domain/entities/checkout_request.dart';
import 'package:billing_app/features/inventory/data/stock_ledger.dart';
import 'package:billing_app/features/inventory/data/stock_ledger_migration.dart';
import 'package:billing_app/features/inventory/domain/entities/stock_movement.dart';
import 'package:billing_app/features/product/data/repositories/product_repository_impl.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/purchase/data/repositories/purchase_repository_impl.dart';
import 'package:billing_app/features/purchase/domain/average_cost.dart';
import 'package:billing_app/features/purchase/domain/entities/purchase.dart';
import 'package:billing_app/features/stock_opname/data/repositories/stock_adjustment_repository_impl.dart';
import 'package:billing_app/features/stock_opname/domain/entities/stock_adjustment.dart';
import 'package:billing_app/features/transaction/data/repositories/void_sale_repository_impl.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/temp_hive.dart';

void main() {
  final db = TempHive();
  late OperationJournal journal;
  var clock = 0;

  setUp(() async {
    await db.open();
    journal = OperationJournal();
  });
  tearDown(() => db.dispose());

  int stockOf(String id) => HiveDatabase.productBox.get(id)!.stock;
  List<StockMovement> ledger(String id) => StockLedger.forProduct(id);

  /// Every movement chain must end at the stored stock.
  void expectConsistent(String id) {
    final m = ledger(id);
    expect(m.first.resultingStock, stockOf(id));
    for (final x in m) {
      expect(x.delta, x.resultingStock - x.previousStock);
    }
  }

  Future<void> sell(String op, int qty) async {
    final r = await CheckoutRepositoryImpl(journal).commitSale(CheckoutRequest(
      operationId: op,
      lines: [
        CheckoutLine(
            productId: 'a', productName: 'A', quantity: qty, unitPrice: 5000)
      ],
      discountAmount: 0,
      paymentMethod: PaymentMethod.cash,
      cashReceived: 1e9,
      createdAt: DateTime(2026, 12, 1, 10),
    ));
    expect(r.isRight(), isTrue);
  }

  StockChangeRequest change(String op, int qty,
          {bool set = true,
          StockAdjustmentReason reason = StockAdjustmentReason.correction}) =>
      StockChangeRequest(
          operationId: op,
          productId: 'a',
          setCount: set,
          quantity: qty,
          reason: reason,
          at: DateTime(2026, 12, 2).add(Duration(minutes: ++clock)));

  test('penjualan dan pembatalan tercatat; kirim ulang tidak dobel', () async {
    await TempHive.product('a', stock: 10, cost: 3000);
    await sell('t1', 4);
    await sell('t1', 4);
    var m = ledger('a');
    expect(m, hasLength(1));
    expect(m.single.type, StockMovementType.sale);
    expect((m.single.previousStock, m.single.resultingStock), (10, 6));
    expect(m.single.unitCost, 3000);

    await VoidSaleRepositoryImpl(journal).voidSale('t1', 'Salah input');
    m = ledger('a');
    expect(m.map((x) => x.type),
        containsAll([StockMovementType.sale, StockMovementType.saleReversal]));
    expectConsistent('a');
  });

  test('produk tanpa hitung stok tidak punya riwayat penjualan', () async {
    await TempHive.product('a', stock: 0, track: false);
    await sell('t1', 3);
    expect(ledger('a'), isEmpty);
  });

  test('barang masuk tercatat dengan harga beli', () async {
    await TempHive.product('a', stock: 10, cost: 10000);
    await PurchaseRepositoryImpl(journal).commitPurchase(Purchase(
      id: 'b1',
      supplier: 'CV Maju',
      createdAt: DateTime(2026, 12, 1),
      items: const [
        PurchaseItem(
            productId: 'a', productName: 'A', quantity: 10, unitCost: 12000)
      ],
    ));
    final m = ledger('a').single;
    expect(m.type, StockMovementType.purchase);
    expect(m.delta, 10);
    expect(m.unitCost, 12000);
    expect(m.reason, 'Dari CV Maju');
    // Contoh rencana: 10 @ 10.000 + 10 @ 12.000 → 11.000
    expect(HiveDatabase.productBox.get('a')!.costPrice, 11000);
  });

  group('Rata-rata tertimbang', () {
    test('modal lama tidak diketahui → harga beli', () {
      expect(
          AverageCost.after(
              stockBefore: 5, costBefore: 0, quantity: 3, unitCost: 2500),
          2500);
    });
    test('stok habis → harga beli', () {
      expect(
          AverageCost.after(
              stockBefore: 0, costBefore: 9000, quantity: 3, unitCost: 2500),
          2500);
    });
    test('tanpa harga beli → modal tetap', () {
      expect(
          AverageCost.after(
              stockBefore: 5, costBefore: 3000, quantity: 3, unitCost: 0),
          3000);
    });
  });

  group('Stock opname & tambah stok', () {
    test('hitung ulang, rusak, tambah stok: semua tercatat dan konsisten',
        () async {
      await TempHive.product('a', stock: 10);
      final repo = StockAdjustmentRepositoryImpl(journal);
      expect((await repo.commitStockChange(change('s1', 8))).isRight(), isTrue);
      await repo.commitStockChange(
          change('s2', 6, reason: StockAdjustmentReason.damaged));
      await repo.commitStockChange(
          change('s3', 12, set: false, reason: StockAdjustmentReason.restock));
      expect(stockOf('a'), 18);
      expect(
          ledger('a').map((m) => m.type).toList(),
          [
            StockMovementType.adjustment,
            StockMovementType.damaged,
            StockMovementType.adjustment,
          ].reversed.toList());
      expect(HiveDatabase.stockAdjustmentBox.length, 3);
      expectConsistent('a');
    });

    test('dihitung dari stok tersimpan, bukan dari layar', () async {
      await TempHive.product('a', stock: 10);
      await sell('t1', 3); // layar masih menampilkan 10
      await StockAdjustmentRepositoryImpl(journal).commitStockChange(
          change('s1', 5, set: false, reason: StockAdjustmentReason.restock));
      expect(stockOf('a'), 12);
      expectConsistent('a');
    });

    test('kirim ulang dengan id sama diabaikan', () async {
      await TempHive.product('a', stock: 10);
      final repo = StockAdjustmentRepositoryImpl(journal);
      await repo.commitStockChange(
          change('s1', 5, set: false, reason: StockAdjustmentReason.restock));
      await repo.commitStockChange(
          change('s1', 5, set: false, reason: StockAdjustmentReason.restock));
      expect(stockOf('a'), 15);
      expect(ledger('a'), hasLength(1));
    });

    test('stok minus dan jumlah sama ditolak', () async {
      await TempHive.product('a', stock: 2);
      final repo = StockAdjustmentRepositoryImpl(journal);
      final minus = await repo.commitStockChange(
          change('s1', -5, set: false, reason: StockAdjustmentReason.lost));
      expect(minus.getLeft().toNullable()!.message, contains('minus'));
      final same = await repo.commitStockChange(change('s2', 2));
      expect(same.isLeft(), isTrue);
      expect(ledger('a'), isEmpty);
    });

    test('produk tanpa hitung stok: hasil hitung jadi saldo awal', () async {
      await TempHive.product('a', stock: 0, track: false);
      await StockAdjustmentRepositoryImpl(journal)
          .commitStockChange(change('s1', 7));
      final p = HiveDatabase.productBox.get('a')!;
      expect((p.trackStock, p.stock), (true, 7));
      expect(ledger('a').single.type, StockMovementType.opening);
    });

    test('mati di tengah penyimpanan: stok dan riwayat tetap sama', () async {
      await TempHive.product('a', stock: 10);
      final failing = OperationJournal(target: (name) {
        if (name == HiveDatabase.stockMovementBoxName) throw StateError('mati');
        return HiveDatabase.boxByName(name);
      });
      final r = await StockAdjustmentRepositoryImpl(failing)
          .commitStockChange(change('s1', 4));
      expect(r.isLeft(), isTrue);
      await db.restart();
      await OperationJournal().recover();
      expect(stockOf('a'), 4);
      expectConsistent('a');
    });
  });

  group('Form produk', () {
    const base = Product(
        id: 'n',
        name: 'Baru',
        barcode: '1',
        price: 5000,
        stock: 12,
        costPrice: 4000);

    test(
        'produk baru dengan stok → saldo awal; ubah stok → penyesuaian; '
        'ubah nama saja → tanpa riwayat', () async {
      final repo = ProductRepositoryImpl(journal);
      await repo.addProduct(base);
      expect(ledger('n').single.type, StockMovementType.opening);
      await repo.updateProduct(base.copyWith(stock: 9));
      expect(ledger('n').first.type, StockMovementType.adjustment);
      expect(ledger('n').first.delta, -3);
      await repo.updateProduct(base.copyWith(stock: 9, name: 'Ganti'));
      expect(ledger('n'), hasLength(2));
      expectConsistent('n');
    });
  });

  group('Saldo awal untuk data lama', () {
    test('sekali per produk yang dihitung, stok 0 dan tanpa hitung dilewati',
        () async {
      await TempHive.product('a', stock: 10);
      await TempHive.product('b', stock: 0);
      await TempHive.product('c', stock: 5, track: false);
      expect(await StockLedgerMigration.run(journal), 1);
      expect(await StockLedgerMigration.run(journal), 0);
      expect(ledger('a').single.type, StockMovementType.opening);
      expect(ledger('a').single.reason, StockLedgerMigration.reason);
      expect(ledger('b'), isEmpty);
      expect(ledger('c'), isEmpty);
    });

    test('riwayat ikut backup dan kembali utuh', () async {
      await TempHive.product('a', stock: 10);
      await sell('t1', 2);
      final json = BackupService.encodeCurrent();
      await HiveDatabase.stockMovementBox.clear();
      await BackupService.replaceAll(BackupCodec.decode(json));
      expect(ledger('a'), hasLength(1));
      expectConsistent('a');
    });
  });
}
