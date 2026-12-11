import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/inventory/data/stock_ledger_migration.dart';
import '../../features/product/data/stock_tracking_migration.dart';
import '../../features/supplier/data/supplier_directory.dart';
import '../data/backup_codec.dart';
import '../data/hive_database.dart';
import '../data/operation_journal.dart';

/// Backup files are plain JSON and NOT encrypted: they contain customer
/// names, phone numbers and kasbon. The UI says so. See
/// docs/TRANSACTION_INTEGRITY.md for the restore safety design.
class BackupService {
  static const String _shopKey = 'shop_details';
  static const String _lastBackupKey = 'last_backup_ms';
  static const String restoreFlagKey = 'restore_in_progress';
  static const String restoreIncompleteKey = 'restore_incomplete';
  static const int reminderDays = 7;

  /// Where pre-restore safety copies are kept. Replaced in tests.
  static Future<Directory> Function() safetyDirectory =
      getApplicationDocumentsDirectory;

  final OperationJournal? journal;
  BackupService({this.journal});

  /// A restore was interrupted and its safety copy was gone, so the data
  /// may be half-restored. Cleared by the next successful restore.
  static bool get restoreIncomplete =>
      HiveDatabase.settingsBox.get(restoreIncompleteKey) == true;

  static DateTime? get lastBackupAt {
    final ms = HiveDatabase.settingsBox.get(_lastBackupKey) as int?;
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// True when there is sales data that has not been backed up recently.
  static bool get isBackupDue {
    if (HiveDatabase.transactionBox.isEmpty) return false;
    final last = lastBackupAt;
    return last == null ||
        DateTime.now().difference(last).inDays >= reminderDays;
  }

  static BackupData collect() => BackupData(
        products: HiveDatabase.productBox.values.toList(),
        shop: HiveDatabase.shopBox.get(_shopKey),
        transactions: HiveDatabase.transactionBox.values.toList(),
        debts: HiveDatabase.debtBox.values.toList(),
        adjustments: HiveDatabase.stockAdjustmentBox.values.toList(),
        purchases: HiveDatabase.purchaseBox.values.toList(),
        expenses: HiveDatabase.expenseBox.values.toList(),
        movements: HiveDatabase.stockMovementBox.values.toList(),
        suppliers: HiveDatabase.supplierBox.values.toList(),
        cashSessions: HiveDatabase.cashSessionBox.values.toList(),
        invoiceCounter: HiveDatabase.settingsBox.get('invoice_counter') as int?,
      );

  static String encodeCurrent() =>
      const JsonEncoder.withIndent('  ').convert(BackupCodec.encode(collect()));

  Future<void> exportBackup() async {
    final json = encodeCurrent();
    final dir = await getTemporaryDirectory();
    final dateStr = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File('${dir.path}/donkap_backup_$dateStr.json');
    await file.writeAsString(json, flush: true);
    final result = await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/json')],
      subject: 'Donkap POS Backup $dateStr',
    );
    if (result.status != ShareResultStatus.dismissed) {
      await HiveDatabase.settingsBox
          .put(_lastBackupKey, DateTime.now().millisecondsSinceEpoch);
    }
  }

  /// Returns 'ok' on success, 'batal' when no file was chosen, otherwise a
  /// message for the user. Current data is untouched unless the whole file
  /// is valid.
  Future<String> importBackup() async {
    // Android 6 knows no MIME type for .json, and a custom filter makes the
    // picker throw there: pick any file and check the name ourselves.
    final FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(type: FileType.any);
    } catch (e) {
      return 'Pemilih file tidak bisa dibuka: $e';
    }
    final path = result?.files.single.path;
    if (path == null) return 'batal';
    if (!path.toLowerCase().endsWith('.json')) {
      return 'Pilih file backup Donkap (berakhiran .json).';
    }
    final String content;
    try {
      content = await File(path).readAsString();
    } catch (_) {
      return 'File tidak bisa dibaca.';
    }
    return restoreFromJson(content);
  }

  /// Validates [json] completely, keeps a safety copy of the current data,
  /// then replaces all data. On any write error the safety copy is put back.
  Future<String> restoreFromJson(String json,
      {Future<void> Function(BackupData data)? replace}) async {
    final BackupData incoming;
    try {
      incoming = BackupCodec.decode(json);
    } on BackupFormatException catch (e) {
      return e.message;
    }
    final write = replace ?? replaceAll;

    Future<String> doRestore() async {
      await journal?.applyPending();
      final safety = await _writeSafetyCopy();
      await HiveDatabase.settingsBox.put(restoreFlagKey, safety.path);
      try {
        await write(incoming);
      } catch (e) {
        await replaceAll(BackupCodec.decode(await safety.readAsString()));
        await HiveDatabase.settingsBox.delete(restoreFlagKey);
        return 'Pemulihan gagal, data lama dikembalikan. ($e)';
      }
      await HiveDatabase.settingsBox.delete(restoreFlagKey);
      await HiveDatabase.settingsBox.delete(restoreIncompleteKey);
      return 'ok';
    }

    try {
      final result =
          journal == null ? await doRestore() : await journal!.run(doRestore);
      if (result == 'ok') {
        // Older backups have legacy products and no stock ledger.
        await StockTrackingMigration.run();
        if (journal != null) {
          await StockLedgerMigration.run(journal!);
          await SupplierMigration.run(journal!);
        }
      }
      return result;
    } catch (e) {
      return 'Pemulihan gagal: $e';
    }
  }

  /// If the app stopped in the middle of a restore, puts back the data from
  /// before the restore. Returns true when that happened.
  static Future<bool> recoverInterruptedRestore() async {
    final path = HiveDatabase.settingsBox.get(restoreFlagKey) as String?;
    if (path == null) return false;
    final file = File(path);
    if (await file.exists()) {
      await replaceAll(BackupCodec.decode(await file.readAsString()));
    } else {
      await HiveDatabase.settingsBox.put(restoreIncompleteKey, true);
    }
    await HiveDatabase.settingsBox.delete(restoreFlagKey);
    return true;
  }

  static Future<File> _writeSafetyCopy() async {
    final dir = Directory('${(await safetyDirectory()).path}/restore_safety');
    await dir.create(recursive: true);
    // Keep only the most recent few safety copies.
    final old = dir.listSync().whereType<File>().toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    for (final f in old.skip(4)) {
      await f.delete();
    }
    final stamp = DateFormat('yyyyMMdd_HHmmss_SSS').format(DateTime.now());
    final file = File('${dir.path}/sebelum_pulihkan_$stamp.json');
    await file.writeAsString(encodeCurrent(), flush: true);
    // A safety copy that cannot be read back is no safety copy.
    BackupCodec.decode(await file.readAsString());
    return file;
  }

  static Future<void> replaceAll(BackupData d) async {
    await HiveDatabase.productBox.clear();
    await HiveDatabase.productBox.putAll({for (final p in d.products) p.id: p});
    await HiveDatabase.shopBox.clear();
    if (d.shop != null) await HiveDatabase.shopBox.put(_shopKey, d.shop!);
    await HiveDatabase.transactionBox.clear();
    await HiveDatabase.transactionBox
        .putAll({for (final t in d.transactions) t.id: t});
    await HiveDatabase.debtBox.clear();
    await HiveDatabase.debtBox.putAll({for (final x in d.debts) x.id: x});
    await HiveDatabase.stockAdjustmentBox.clear();
    await HiveDatabase.stockAdjustmentBox
        .putAll({for (final a in d.adjustments) a.id: a});
    await HiveDatabase.purchaseBox.clear();
    await HiveDatabase.purchaseBox
        .putAll({for (final p in d.purchases) p.id: p});
    await HiveDatabase.expenseBox.clear();
    await HiveDatabase.expenseBox.putAll({for (final e in d.expenses) e.id: e});
    await HiveDatabase.cashSessionBox.clear();
    await HiveDatabase.cashSessionBox
        .putAll({for (final c in d.cashSessions) c.id: c});
    await HiveDatabase.supplierBox.clear();
    await HiveDatabase.supplierBox
        .putAll({for (final s in d.suppliers) s.id: s});
    await HiveDatabase.stockMovementBox.clear();
    await HiveDatabase.stockMovementBox
        .putAll({for (final m in d.movements) m.id: m});
    await HiveDatabase.settingsBox.put('invoice_counter', invoiceCounterFor(d));
  }

  static final _invoicePattern = RegExp(r'^INV-(\d+)$');

  /// Never below the highest restored INV number: backups from before the
  /// counter was saved would otherwise restart at INV-0001 and repeat
  /// invoice numbers.
  static int invoiceCounterFor(BackupData d) {
    var counter = d.invoiceCounter ?? 0;
    for (final t in d.transactions) {
      final m = _invoicePattern.firstMatch(t.invoiceNumberRaw ?? '');
      final n = m == null ? null : int.tryParse(m.group(1)!);
      if (n != null && n > counter) counter = n;
    }
    return counter;
  }
}
