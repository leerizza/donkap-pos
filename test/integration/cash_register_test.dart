import 'package:billing_app/core/data/backup_codec.dart';
import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/core/utils/backup_service.dart';
import 'package:billing_app/features/cash/data/repositories/cash_repository.dart';
import 'package:billing_app/features/cash/domain/cash_session.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/temp_hive.dart';

void main() {
  final db = TempHive();
  setUp(db.open);
  tearDown(db.dispose);

  test('buka, catat kas, tutup; ringkasan dibekukan; tidak bisa buka dua',
      () async {
    final repo = CashRepository();
    final opened = (await repo.openShift(100000, DateTime(2026, 12, 10, 8)))
        .getOrElse((f) => fail(f.message));
    expect((await repo.openShift(5000, DateTime(2026, 12, 10, 9))).isLeft(),
        isTrue);

    final entry = CashEntry(
        id: 'e1', isIn: false, amount: 20000, at: DateTime(2026, 12, 10, 10));
    await repo.addEntry(opened.id, entry);
    await repo.addEntry(opened.id, entry);
    expect(repo.open!.entries, hasLength(1));

    final summary = CashSummary.compute(
        session: repo.open!,
        end: DateTime(2026, 12, 10, 20),
        transactions: const [],
        debts: const [],
        expenses: const []);
    expect(summary.expected, 80000);
    await repo.closeShift(opened.id,
        counted: 78000, summary: summary, at: DateTime(2026, 12, 10, 20));
    expect(repo.open, isNull);
    final closed = repo.all().single;
    expect(closed.difference, -2000);
    expect(closed.closedSummary!.expected, 80000);
    expect(
        (await repo.addEntry(opened.id, entry.copyWithId('e2'))).isLeft(),
        isTrue);
  });

  test('kas harian ikut backup', () async {
    final repo = CashRepository();
    await repo.openShift(100000, DateTime(2026, 12, 10, 8));
    final json = BackupService.encodeCurrent();
    await HiveDatabase.cashSessionBox.clear();
    await BackupService.replaceAll(BackupCodec.decode(json));
    expect(repo.open!.openingBalance, 100000);
  });
}

extension on CashEntry {
  CashEntry copyWithId(String id) =>
      CashEntry(id: id, isIn: this.isIn, amount: amount, note: note, at: at);
}
