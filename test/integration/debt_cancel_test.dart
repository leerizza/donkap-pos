import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/core/error/failure.dart';
import 'package:billing_app/features/debt/data/models/debt_model.dart';
import 'package:billing_app/features/debt/data/repositories/debt_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/temp_hive.dart';

void main() {
  final db = TempHive();
  final repo = DebtRepositoryImpl();
  final at = DateTime(2026, 12, 11, 10);
  setUp(db.open);
  tearDown(() => db.dispose());

  Future<void> debt(String id,
      {String transactionId = '', bool paid = false}) async {
    await HiveDatabase.debtBox.put(
        id,
        DebtModel(
          id: id,
          customerName: 'Bu Ani',
          amount: 20000,
          createdAtMs: 1,
          transactionId: transactionId,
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
}
