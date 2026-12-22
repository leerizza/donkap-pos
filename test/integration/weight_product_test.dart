import 'dart:convert';

import 'package:billing_app/core/data/backup_codec.dart';
import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/core/data/operation_journal.dart';
import 'package:billing_app/core/utils/backup_service.dart';
import 'package:billing_app/features/billing/data/repositories/checkout_repository_impl.dart';
import 'package:billing_app/features/billing/domain/entities/cart_item.dart';
import 'package:billing_app/features/billing/domain/entities/checkout_request.dart';
import 'package:billing_app/features/inventory/data/stock_ledger.dart';
import 'package:billing_app/features/product/data/models/product_model.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/product/domain/product_import.dart';
import 'package:billing_app/features/purchase/data/repositories/purchase_repository_impl.dart';
import 'package:billing_app/features/purchase/domain/entities/purchase.dart';
import 'package:billing_app/features/transaction/data/repositories/void_sale_repository_impl.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/temp_hive.dart';

/// Telur Rp 28.000/kg, modal Rp 25.000/kg, stok 3 kg.
Future<ProductModel> _telur({int grams = 3000}) async {
  final p = ProductModel(
      id: 't',
      name: 'Telur',
      barcode: '',
      price: 28000,
      stock: grams,
      costPrice: 25000,
      trackStockRaw: true,
      soldByWeight: true);
  await HiveDatabase.productBox.put('t', p);
  return p;
}

CheckoutRequest _sale(String op, Product p, int grams) {
  final c = CartItem(product: p, quantity: grams);
  return CheckoutRequest(
    operationId: op,
    lines: [
      CheckoutLine(
          productId: p.id,
          productName: p.name,
          quantity: grams,
          unitPrice: c.unitPrice,
          lineTotal: c.total,
          priceBasis: p.priceBasis)
    ],
    discountAmount: 0,
    paymentMethod: PaymentMethod.cash,
    cashReceived: 1e9,
    createdAt: DateTime(2026, 12, 1, 10),
  );
}

void main() {
  final db = TempHive();
  late OperationJournal journal;
  late CheckoutRepositoryImpl checkout;

  setUp(() async {
    await db.open();
    BackupService.safetyDirectory = () async => db.dir;
    journal = OperationJournal();
    checkout = CheckoutRepositoryImpl(journal);
  });
  tearDown(() => db.dispose());

  int stock() => HiveDatabase.productBox.get('t')!.stock;

  test('jual ¼ kg: stok berkurang 250 g, harga & laba benar', () async {
    final p = await _telur();
    final tx = (await checkout.commitSale(_sale('op1', p, 250)))
        .getOrElse((f) => fail(f.message));
    expect(stock(), 2750);
    expect(tx.totalAmount, 7000);
    final item = tx.items.single;
    expect(item.priceBasis, 1000);
    expect(item.price, 28000);
    expect(item.qtyText, '0,25 kg');
    expect(tx.profit, 7000 - 6250);
    expect(tx.itemCount, 1);
    final m = StockLedger.forProduct('t').single;
    expect(m.delta, -250);
  });

  test('melebihi stok ditolak dengan sisa dalam kg', () async {
    final p = await _telur(grams: 400);
    final r = await checkout.commitSale(_sale('op1', p, 500));
    expect(r.getLeft().toNullable()!.message,
        'Stok Telur tidak cukup. Sisa 0,4 kg.');
    expect(stock(), 400);
  });

  test('keranjang dengan cara jual lama ditolak, stok utuh', () async {
    final p = await _telur();
    final asPieces = p.copyWith(soldByWeight: false);
    final r = await checkout.commitSale(_sale('op1', asPieces, 2));
    expect(r.getLeft().toNullable()!.message, contains('Cara jual Telur'));
    expect(stock(), 3000);
    expect(HiveDatabase.transactionBox.isEmpty, isTrue);
  });

  test('batal transaksi mengembalikan gramnya', () async {
    final p = await _telur();
    final tx = (await checkout.commitSale(_sale('op1', p, 750)))
        .getOrElse((f) => fail(f.message));
    expect(stock(), 2250);
    final r = await VoidSaleRepositoryImpl(journal).voidSale(tx.id, 'salah');
    expect(r.isRight(), isTrue);
    expect(stock(), 3000);
  });

  test('barang masuk dalam kg: stok gram & modal rata-rata per kg', () async {
    await _telur(grams: 2000);
    final r = await PurchaseRepositoryImpl(journal).commitPurchase(Purchase(
      id: 'b1',
      createdAt: DateTime(2026, 12, 2),
      items: const [
        PurchaseItem(
            productId: 't',
            productName: 'Telur',
            quantity: 8000,
            unitCost: 26000,
            priceBasis: 1000)
      ],
    ));
    expect(r.isRight(), isTrue);
    final p = HiveDatabase.productBox.get('t')!;
    expect(p.stock, 10000);
    // (2 kg × 25.000 + 8 kg × 26.000) / 10 kg
    expect(p.costPrice, 25800);
    expect(HiveDatabase.purchaseBox.get('b1')!.total, 208000);
  });

  test('barang masuk dengan cara jual lama ditolak', () async {
    await _telur();
    final r = await PurchaseRepositoryImpl(journal).commitPurchase(Purchase(
      id: 'b1',
      createdAt: DateTime(2026, 12, 2),
      items: const [
        PurchaseItem(
            productId: 't', productName: 'Telur', quantity: 5, unitCost: 26000)
      ],
    ));
    expect(r.getLeft().toNullable()!.message, contains('Cara jual Telur'));
    expect(stock(), 3000);
  });

  group('backup v6', () {
    test('ekspor lalu pulihkan menjaga data timbangan', () async {
      final p = await _telur();
      await HiveDatabase.productBox.put(
          't', ProductModel.fromEntity(p.copyWith(quickButton: true)));
      await checkout.commitSale(_sale('op1', p, 250));
      final json = BackupService.encodeCurrent();
      expect(jsonDecode(json)['version'], 6);
      await HiveDatabase.productBox.clear();
      await HiveDatabase.transactionBox.clear();
      expect(await BackupService().restoreFromJson(json), 'ok');
      final back = HiveDatabase.productBox.get('t')!;
      expect(back.soldByWeight, isTrue);
      expect(back.quickButton, isTrue);
      expect(back.stock, 2750);
      final item = HiveDatabase.transactionBox.values.single.items.single;
      expect(item.priceBasis, 1000);
      expect(item.totalCost, 6250);
    });

    test('backup v5 lama: semua produk per pcs', () {
      final d = BackupCodec.decode(jsonEncode({
        'version': 5,
        'products': [
          {'id': 'a', 'name': 'A', 'price': 1000, 'stock': 3}
        ],
        'transactions': [
          {
            'id': 'x',
            'createdAtMs': 1,
            'totalAmount': 2000,
            'items': [
              {'productId': 'a', 'price': 1000, 'quantity': 2, 'total': 2000}
            ]
          }
        ],
      }));
      expect(d.products.single.soldByWeight, isFalse);
      expect(d.products.single.quickButton, isFalse);
      expect(d.transactions.single.items.single.priceBasis, 1);
    });

    test('basis harga tidak dikenal ditolak', () {
      expect(
          () => BackupCodec.decode(jsonEncode({
                'version': 6,
                'products': [],
                'transactions': [
                  {
                    'id': 'x',
                    'createdAtMs': 1,
                    'totalAmount': 1,
                    'items': [
                      {
                        'productId': 'a',
                        'price': 1,
                        'quantity': 1,
                        'total': 1,
                        'priceBasis': 7
                      }
                    ]
                  }
                ],
              })),
          throwsA(isA<BackupFormatException>()));
    });
  });

  test('impor Excel: stok produk timbangan dibaca dalam kg', () async {
    final p = await _telur();
    final plan = ImportPlan.build([
      [ImportColumns.name, ImportColumns.price, ImportColumns.stock],
      ['Telur', '29.000', '12,5'],
    ], [p], updateExisting: true);
    final row = plan.rows.single;
    expect(row.errors, isEmpty);
    expect(row.result!.stock, 12500);
    expect(row.result!.price, 29000);
    expect(row.result!.soldByWeight, isTrue);
  });
}
