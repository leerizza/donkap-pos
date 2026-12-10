import 'dart:io';

import 'package:excel/excel.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/data/operation_journal.dart';
import '../../../../core/error/failure.dart';
import '../../domain/product_import.dart';
import '../repositories/product_repository_impl.dart';

/// Reads the spreadsheet and saves an [ImportPlan] in one journal record.
class ProductImportService {
  final OperationJournal journal;
  ProductImportService(this.journal);

  /// First sheet as text cells. Throws [FormatException] for a file that is
  /// not a readable .xlsx.
  static List<List<String>> readTable(List<int> bytes) {
    final Excel book;
    try {
      book = Excel.decodeBytes(bytes);
    } catch (_) {
      throw const FormatException(
          'File tidak bisa dibaca. Simpan sebagai .xlsx lalu coba lagi.');
    }
    final sheet = book.tables.values.firstOrNull;
    if (sheet == null) return const [];
    return [
      for (final row in sheet.rows) [for (final c in row) cellText(c?.value)]
    ];
  }

  static String cellText(CellValue? v) => switch (v) {
        null => '',
        IntCellValue(:final value) => '$value',
        DoubleCellValue(:final value) =>
          value == value.roundToDouble() ? '${value.toInt()}' : '$value',
        TextCellValue() => v.value.text ?? '',
        _ => v.toString(),
      };

  /// Saves every create/update row at once: all or nothing. [operationId]
  /// is made once per import screen, so a retry adds nothing twice (new
  /// products already carry their ids in the plan).
  Future<Either<Failure, int>> commit(ImportPlan plan, String operationId) {
    return journal.run(() async {
      try {
        await journal.applyPending();
        final at = DateTime.now();
        final writes = <JournalWrite>[
          for (final r in plan.toSave)
            ...productWrites(r.result!, operationId, 'Impor Excel', at),
        ];
        if (writes.isEmpty) return const Right(0);
        await journal.commit(operationId, 'product_import', writes);
        return Right(plan.toSave.length);
      } catch (e) {
        return Left(CacheFailure('Impor gagal disimpan: $e'));
      }
    });
  }

  /// Empty template with the expected columns and a sheet of instructions.
  static Future<void> shareTemplate() async {
    final book = Excel.createExcel();
    final sheet = book['Produk'];
    book.delete('Sheet1');
    sheet.appendRow([for (final c in ImportColumns.all) TextCellValue(c)]);
    final help = book['Petunjuk'];
    for (final line in [
      'Isi satu barang per baris di sheet Produk. Baris 1 jangan diubah.',
      'Wajib: Nama Barang dan Harga Jual. Kolom lain boleh kosong.',
      'Harga ditulis angka saja, contoh 15000 atau 15.000.',
      'Stok kosong = stok barang itu tidak dihitung.',
      'Satuan: nama satuan dasar, contoh pcs, bungkus, botol.',
      'Harga Grosir dan Minimal Grosir diisi berdua atau dikosongkan berdua.',
      'Barang yang barcodenya (atau namanya, bila tanpa barcode) sudah ada '
          'hanya diperbarui bila Anda memilih "Perbarui produk yang sudah ada".',
    ]) {
      help.appendRow([TextCellValue(line)]);
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/template-impor-produk.xlsx');
    await file.writeAsBytes(book.save()!);
    await Share.shareXFiles([XFile(file.path)],
        subject: 'Template impor produk');
  }
}
