import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/core/data/operation_journal.dart';
import 'package:billing_app/core/error/failure.dart';
import 'package:billing_app/features/debt/data/models/debt_model.dart';
import 'package:billing_app/features/debt/data/repositories/debt_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/temp_hive.dart';

void main() {
  final db = TempHive();
  late DebtRepositoryImpl repo;
  final at = DateTime(2026, 12, 11, 10);
  setUp(() async {
    await db.open();
    repo = DebtRepositoryImpl(OperationJournal());
  });
  tearDown(() => db.dispose());

  Future<void> debt(String id,
      {String transactionId = '',
      bool paid = false,
      int createdAtMs = 1,
      int? cancelledAtMs}) async {
    await HiveDatabase.debtBox.put(
        id,
        DebtModel(
          id: id,
          customerName: 'Bu Ani',
          amount: 20000,
          createdAtMs: createdAtMs,
          transactionId: transactionId,
          cancelledAtMs: cancelledAtMs,
          paymentModels: [
            if (paid) DebtPaymentModel(id: 'p', amount: 5000, paidAtMs: 2),
          ],
        ));
  }

  String? problem(Object r) =>
      (r as dynamic).fold((Failure f) => f.message, (_) => null) as String?;

  test('kasbon manual tanpa cicilan dibatalkan, catatan tetap ada', () async {
    await debt('d1');
    expect(problem(await repo.cancelManualDebt('d1', at)), isNull);
    final d = HiveDatabase.debtBox.get('d1')!;
    expect(d.cancelledAt, at);
    expect(d.remaining, 0);
  });

  test('kasbon yang sudah dicicil ditolak dan tidak berubah', () async {
    await debt('d1', paid: true);
    expect(problem(await repo.cancelManualDebt('d1', at)), contains('dicicil'));
    final d = HiveDatabase.debtBox.get('d1')!;
    expect(d.isCancelled, isFalse);
    expect(d.payments, hasLength(1));
  });

  test('kasbon dari penjualan hanya lewat batal transaksi', () async {
    await debt('d1', transactionId: 'tx1');
    expect(problem(await repo.cancelManualDebt('d1', at)),
        contains('batal transaksi'));
    expect(HiveDatabase.debtBox.get('d1')!.isCancelled, isFalse);
  });

  test('dibatalkan dua kali ditolak', () async {
    await debt('d1');
    await repo.cancelManualDebt('d1', at);
    expect(problem(await repo.cancelManualDebt('d1', DateTime(2027))),
        contains('sudah dibatalkan'));
    expect(HiveDatabase.debtBox.get('d1')!.cancelledAt, at);
  });

  test('bayar kasbon memakai data tersimpan: kasbon batal tidak hidup lagi',
      () async {
    await debt('lama', createdAtMs: 1, cancelledAtMs: 5);
    await debt('baru', createdAtMs: 2);
    expect(problem(await repo.payCustomerDebt('bu ani', 8000, at: at)), isNull);
    final lama = HiveDatabase.debtBox.get('lama')!;
    expect(lama.isCancelled, isTrue);
    expect(lama.payments, isEmpty);
    final baru = HiveDatabase.debtBox.get('baru')!;
    expect(baru.paid, 8000);
    expect(baru.payments.single.paidAt, at);
    expect(HiveDatabase.journalBox.isEmpty, isTrue);
  });

  test('bayar tanpa kasbon terbuka ditolak, tidak ada yang ditulis', () async {
    await debt('d1', cancelledAtMs: 5);
    expect(problem(await repo.payCustomerDebt('Bu Ani', 1000, at: at)),
        contains('belum lunas'));
    expect(HiveDatabase.debtBox.get('d1')!.payments, isEmpty);
  });
}
