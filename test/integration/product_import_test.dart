import 'package:billing_app/core/data/backup_codec.dart';
import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/core/data/operation_journal.dart';
import 'package:billing_app/core/utils/backup_service.dart';
import 'package:billing_app/features/inventory/data/stock_ledger.dart';
import 'package:billing_app/features/inventory/domain/entities/stock_movement.dart';
import 'package:billing_app/features/product/data/import/product_import_service.dart';
import 'package:billing_app/features/product/data/models/product_model.dart';
import 'package:billing_app/features/product/domain/entities/product.dart';
import 'package:billing_app/features/product/domain/product_import.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/temp_hive.dart';

const header = [
  'Nama Barang',
  'Barcode',
  'Kategori',
  'Harga Modal',
  'Harga Jual',
  'Stok',
  'Satuan',
  'Harga Grosir',
  'Minimal Grosir'
];

void main() {
  final db = TempHive();
  late OperationJournal journal;
  setUp(() async {
    await db.open();
    journal = OperationJournal();
  });
  tearDown(db.dispose);

  List<Product> stored() => HiveDatabase.productBox.values.toList();

  test('baris valid, bermasalah, ganda, dan yang sudah ada', () async {
    await TempHive.product('a', stock: 4); // barcode bc-a, nama "Produk a"
    final plan = ImportPlan.build([
      header,
      ['Gula 1kg', '899', 'Sembako', '14.000', '16.000', '20', 'pcs', '', ''],
      ['Kopi', '', '', '', 'Rp 2.500', '', 'sachet', '2300', '10'],
      ['', '1', '', '', '1000', '', '', '', ''],
      ['Teh', '77', '', '', '3000', '-1', '', '', ''],
      ['Teh A', '55', '', '', '3000', '', '', '', ''],
      ['Teh B', '55', '', '', '3000', '', '', '', ''],
      ['Sabun', '66', '', '', '3000', '', '', '2500', ''],
      ['Produk A baru', 'bc-a', '', '', '6000', '9', '', '', ''],
      ['produk a', '', '', '', '', '', '', '', ''],
      ['', '', '', '', '', '', '', '', ''],
    ], stored(), updateExisting: false);

    expect(plan.missingColumns, isEmpty);
    final byLine = {for (final r in plan.rows) r.line: r};
    expect(byLine[2]!.action, ImportAction.create);
    expect(byLine[2]!.result!.stock, 20);
    expect(byLine[2]!.result!.trackStock, isTrue);
    expect(byLine[2]!.result!.costPrice, 14000);
    expect(byLine[3]!.result!.trackStock, isFalse);
    expect(byLine[3]!.result!.price, 2500);
    expect(byLine[3]!.result!.wholesaleMinQty, 10);
    expect(byLine[3]!.result!.unit, 'sachet');
    expect(byLine[4]!.errors.single, contains('Nama Barang'));
    expect(byLine[5]!.errors.single, contains('Stok'));
    expect(byLine[6]!.action, ImportAction.invalid);
    expect(byLine[7]!.action, ImportAction.invalid);
    expect(byLine[8]!.errors.single, contains('bersama'));
    expect(byLine[9]!.action, ImportAction.skip);
    expect(byLine[10]!.action, ImportAction.skip);
    expect(byLine.containsKey(11), isFalse);
  });

  test('kolom wajib hilang ditolak; judul kolom tidak peka huruf', () {
    expect(
        ImportPlan.build([
          ['nama barang', 'harga'],
        ], const [], updateExisting: false)
            .missingColumns,
        ['Harga Jual']);
    final ok = ImportPlan.build([
      ['  NAMA  barang ', 'harga jual', 'Lain'],
      ['X', '1000', 'abc'],
    ], const [], updateExisting: false);
    expect(ok.unknownColumns, ['Lain']);
    expect(ok.count(ImportAction.create), 1);
  });

  test('perbarui: hanya sel terisi yang berubah, stok tercatat di riwayat',
      () async {
    await TempHive.product('a', stock: 4, price: 5000, cost: 3000);
    final plan = ImportPlan.build([
      header,
      ['Produk a', 'bc-a', '', '', '6000', '9', '', '', ''],
      ['Baru', '', '', '', '1000', '5', '', '', ''],
    ], stored(), updateExisting: true);
    final r = await ProductImportService(journal).commit(plan, 'imp-1');
    expect(r.getOrElse((f) => fail(f.message)), 2);

    final a = HiveDatabase.productBox.get('a')!;
    expect(a.price, 6000);
    expect(a.costPrice, 3000);
    expect(a.stock, 9);
    final moves = StockLedger.forProduct('a');
    expect(moves.single.type, StockMovementType.adjustment);
    expect(moves.single.previousStock, 4);
    expect(moves.single.reason, 'Impor Excel');

    final baru = stored().firstWhere((p) => p.name == 'Baru');
    expect(StockLedger.forProduct(baru.id).single.type,
        StockMovementType.opening);

    // Retry with the same operation adds nothing.
    await ProductImportService(journal).commit(plan, 'imp-1');
    expect(stored(), hasLength(2));
    expect(HiveDatabase.stockMovementBox.length, 2);
  });

  test('barcode milik satuan produk lain ditolak', () {
    const p = Product(
        id: 'm',
        name: 'Mie',
        barcode: '1',
        price: 3000,
        extraUnits: [ProductUnit(name: 'Dus', size: 40, barcode: '40')]);
    final plan = ImportPlan.build([
      header,
      ['Lain', '40', '', '', '1000', '', '', '', ''],
    ], [p], updateExisting: true);
    expect(plan.rows.single.errors.single, contains('satuan dari Mie'));
  });

  test('angka: format ribuan, desimal, dan teks', () {
    expect(ImportPlan.parseNumber('15.000'), 15000);
    expect(ImportPlan.parseNumber('15,000'), 15000);
    expect(ImportPlan.parseNumber('Rp 1.250.000'), 1250000);
    expect(ImportPlan.parseNumber('12.5'), 12.5);
    expect(ImportPlan.parseNumber('abc'), isNull);
  });

  test('membaca file xlsx: angka dan teks', () {
    final book = Excel.createExcel();
    final s = book['Sheet1'];
    s.appendRow([for (final h in header) TextCellValue(h)]);
    s.appendRow([
      TextCellValue('Gula'),
      TextCellValue('00123'),
      TextCellValue(''),
      IntCellValue(14000),
      DoubleCellValue(16000.0),
      IntCellValue(3),
    ]);
    final table = ProductImportService.readTable(book.save()!);
    expect(table[1].take(6), ['Gula', '00123', '', '14000', '16000', '3']);
    expect(() => ProductImportService.readTable([1, 2, 3]),
        throwsFormatException);
  });

  test('satuan produk ikut backup', () async {
    await HiveDatabase.productBox.put(
        'm',
        ProductModel.fromEntity(const Product(
            id: 'm',
            name: 'Mie',
            barcode: '1',
            price: 3000,
            unit: 'bungkus',
            extraUnits: [
              ProductUnit(name: 'Dus', size: 40, barcode: '40', price: 100000)
            ])));
    final json = BackupService.encodeCurrent();
    await HiveDatabase.productBox.clear();
    await BackupService.replaceAll(BackupCodec.decode(json));
    final m = HiveDatabase.productBox.get('m')!;
    expect(m.unit, 'bungkus');
    expect(m.extraUnits.single.price, 100000);
  });
}
