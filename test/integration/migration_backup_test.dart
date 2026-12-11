import 'dart:convert';
import 'dart:io';

import 'package:billing_app/core/data/backup_codec.dart';
import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/core/data/operation_journal.dart';
import 'package:billing_app/core/utils/backup_service.dart';
import 'package:billing_app/features/product/data/models/product_model.dart';
import 'package:billing_app/features/product/data/stock_tracking_migration.dart';
import 'package:billing_app/features/transaction/data/models/transaction_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/temp_hive.dart';

void main() {
  final db = TempHive();
  setUp(() async {
    await db.open();
    BackupService.safetyDirectory = () async => db.dir;
  });
  tearDown(() => db.dispose());

  group('Migrasi hitung stok', () {
    test('produk lama: stok > 0 dihitung, stok 0 tidak (perilaku lama)',
        () async {
      await TempHive.product('ada', stock: 4, track: null);
      await TempHive.product('nol', stock: 0, track: null);
      await TempHive.product('baru', stock: 0, track: true);

      expect(await StockTrackingMigration.run(), 2);
      expect(HiveDatabase.productBox.get('ada')!.trackStockRaw, isTrue);
      expect(HiveDatabase.productBox.get('nol')!.trackStockRaw, isFalse);
      expect(HiveDatabase.productBox.get('baru')!.trackStockRaw, isTrue);
      expect(
          HiveDatabase.settingsBox
              .get(StockTrackingMigration.untrackedCountKey),
          1);
      expect(await StockTrackingMigration.run(), 0, reason: 'hanya sekali');
    });

    test('data produk lain tidak berubah', () async {
      await HiveDatabase.productBox.put(
          'x',
          ProductModel(
              id: 'x',
              name: 'Kopi',
              barcode: '1',
              price: 2000,
              stock: 3,
              costPrice: 1500,
              wholesaleMinQty: 10,
              wholesalePrice: 1800));
      await StockTrackingMigration.run();
      final p = HiveDatabase.productBox.get('x')!;
      expect([p.costPrice, p.wholesalePrice, p.stock], [1500, 1800, 3]);
    });
  });

  group('Backup & pulihkan', () {
    final service = BackupService(journal: OperationJournal());

    Future<void> seed() async {
      await TempHive.product('a', stock: 7);
      await HiveDatabase.settingsBox.put('invoice_counter', 12);
    }

    test('file rusak/terpotong ditolak dan data lama utuh', () async {
      await seed();
      final full = BackupService.encodeCurrent();
      final msg =
          await service.restoreFromJson(full.substring(0, full.length ~/ 2));
      expect(msg, contains('tidak'));
      expect(HiveDatabase.productBox.get('a')!.stock, 7);
    });

    test('nilai tidak valid dilaporkan semuanya, tidak ada yang ditulis',
        () async {
      await seed();
      final bad = jsonEncode({
        'version': 4,
        'products': [
          {'id': 'p', 'name': 'X', 'price': -5, 'stock': 1},
          {'id': 'p', 'name': 'Y', 'price': 100, 'stock': 'banyak'},
        ],
        'transactions': [],
      });
      final msg = await service.restoreFromJson(bad);
      expect(msg, contains('nilai uang "price" tidak valid'));
      expect(msg, contains('id ganda'));
      expect(HiveDatabase.productBox.keys, ['a']);
    });

    test('versi lebih baru ditolak dengan pesan jelas', () async {
      final msg = await service.restoreFromJson(
          jsonEncode({'version': 99, 'products': [], 'transactions': []}));
      expect(msg, contains('lebih baru'));
    });

    test('backup v1 lama tetap bisa dipulihkan', () async {
      final v1 = jsonEncode({
        'version': 1,
        'products': [
          {'id': 'p1', 'name': 'Teh', 'barcode': '9', 'price': 3000, 'stock': 0}
        ],
        'shop': {'name': 'Toko Lama'},
        'transactions': [
          {
            'id': 't1',
            'createdAtMs': 1700000000000,
            'totalAmount': 3000,
            'items': [
              {
                'productId': 'p1',
                'productName': 'Teh',
                'price': 3000,
                'quantity': 1,
                'total': 3000
              }
            ]
          }
        ],
      });
      expect(await service.restoreFromJson(v1), 'ok');
      await StockTrackingMigration.run();
      expect(HiveDatabase.productBox.get('p1')!.trackStock, isFalse);
      expect(HiveDatabase.transactionBox.get('t1')!.totalAmount, 3000);
      expect(HiveDatabase.shopBox.get('shop_details')!.name, 'Toko Lama');
    });

    test('ekspor lalu pulihkan v4 menghasilkan data yang sama', () async {
      await seed();
      final json = BackupService.encodeCurrent();
      await HiveDatabase.productBox.clear();
      expect(await service.restoreFromJson(json), 'ok');
      expect(HiveDatabase.productBox.get('a')!.stock, 7);
      expect(HiveDatabase.productBox.get('a')!.trackStockRaw, isTrue);
      expect(HiveDatabase.settingsBox.get('invoice_counter'), 12);
    });

    test('backup tanpa penghitung invoice: lanjut dari INV tertinggi',
        () async {
      final json = jsonEncode(BackupCodec.encode(BackupData(transactions: [
        for (final n in [3, 41, 7])
          TransactionModel(
              id: 't$n',
              createdAtMs: n,
              itemModels: const [],
              totalAmount: 1000,
              invoiceNumberRaw: 'INV-${n.toString().padLeft(4, '0')}'),
        TransactionModel(
            id: 'lama', createdAtMs: 1, itemModels: const [], totalAmount: 1),
      ])));
      expect(await service.restoreFromJson(json), 'ok');
      expect(HiveDatabase.settingsBox.get('invoice_counter'), 41);
    });

    test('penghitung di backup tidak diturunkan oleh nomor transaksi', () {
      expect(
          BackupService.invoiceCounterFor(
              BackupData(invoiceCounter: 50, transactions: [
            TransactionModel(
                id: 'a',
                createdAtMs: 1,
                itemModels: const [],
                totalAmount: 1,
                invoiceNumberRaw: 'INV-0009'),
          ])),
          50);
    });

    test('penulisan gagal di tengah: data lama dikembalikan', () async {
      await seed();
      final incoming = jsonEncode(BackupCodec.encode(BackupData(products: [
        ProductModel(id: 'z', name: 'Baru', barcode: '', price: 1, stock: 1),
      ])));
      final msg = await service.restoreFromJson(incoming, replace: (d) async {
        await HiveDatabase.productBox.clear();
        throw StateError('disk penuh');
      });
      expect(msg, contains('data lama dikembalikan'));
      expect(HiveDatabase.productBox.keys, ['a']);
      expect(
          HiveDatabase.settingsBox.get(BackupService.restoreFlagKey), isNull);
    });

    test('aplikasi mati saat memulihkan: dibuka lagi kembali ke data lama',
        () async {
      await seed();
      final safety = File('${db.dir.path}/safety.json')
        ..writeAsStringSync(BackupService.encodeCurrent());
      // State after a crash halfway through a restore.
      await HiveDatabase.productBox.clear();
      await HiveDatabase.settingsBox
          .put(BackupService.restoreFlagKey, safety.path);
      await db.restart();

      expect(await BackupService.recoverInterruptedRestore(), isTrue);
      expect(HiveDatabase.productBox.get('a')!.stock, 7);
      expect(
          HiveDatabase.settingsBox.get(BackupService.restoreFlagKey), isNull);
    });

    test('salinan pengaman hilang: ditandai belum lengkap sampai dipulihkan',
        () async {
      await seed();
      final json = BackupService.encodeCurrent();
      await HiveDatabase.settingsBox.put(
          BackupService.restoreFlagKey, '${db.dir.path}/tidak_ada.json');
      await db.restart();

      expect(await BackupService.recoverInterruptedRestore(), isTrue);
      expect(BackupService.restoreIncomplete, isTrue);
      expect(
          HiveDatabase.settingsBox.get(BackupService.restoreFlagKey), isNull);

      expect(await service.restoreFromJson(json), 'ok');
      expect(BackupService.restoreIncomplete, isFalse);
    });
  });
}
