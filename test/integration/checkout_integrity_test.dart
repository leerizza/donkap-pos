import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/core/data/operation_journal.dart';
import 'package:billing_app/core/error/failure.dart';
import 'package:billing_app/features/billing/data/repositories/checkout_repository_impl.dart';
import 'package:billing_app/features/billing/domain/entities/checkout_request.dart';
import 'package:billing_app/features/billing/domain/usecases/complete_checkout.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/temp_hive.dart';

CheckoutRequest _sale(String op, Map<String, int> qty,
        {PaymentMethod method = PaymentMethod.cash,
        double cash = 1e9,
        String customer = ''}) =>
    CheckoutRequest(
      operationId: op,
      lines: [
        for (final e in qty.entries)
          CheckoutLine(
              productId: e.key,
              productName: 'Produk ${e.key}',
              quantity: e.value,
              unitPrice: 5000),
      ],
      discountAmount: 0,
      paymentMethod: method,
      cashReceived: cash,
      customerName: customer,
      createdAt: DateTime(2026, 12, 1, 10),
    );

void main() {
  final db = TempHive();
  late OperationJournal journal;
  late CompleteCheckoutUseCase checkout;

  setUp(() async {
    await db.open();
    journal = OperationJournal();
    checkout = CompleteCheckoutUseCase(CheckoutRepositoryImpl(journal));
  });
  tearDown(() => db.dispose());

  int stockOf(String id) => HiveDatabase.productBox.get(id)!.stock;

  test('penjualan tersimpan lengkap: transaksi, stok, nomor nota', () async {
    await TempHive.product('a', stock: 10);
    final r = await checkout(_sale('op1', {'a': 3}));
    final tx = r.getOrElse((f) => fail(f.message));
    expect(tx.invoiceNumber, 'INV-0001');
    expect(tx.items.single.costPrice, 3000);
    expect(tx.items.single.stockDeducted, isTrue);
    expect(stockOf('a'), 7);
    expect(HiveDatabase.transactionBox.length, 1);
    expect(HiveDatabase.journalBox.isEmpty, isTrue);
  });

  test('stok 0 pada produk yang dihitung ditolak', () async {
    await TempHive.product('a', stock: 0);
    final r = await checkout(_sale('op1', {'a': 1}));
    expect(r.getLeft().toNullable(),
        const ValidationFailure('Produk a sudah habis.'));
    expect(HiveDatabase.transactionBox.isEmpty, isTrue);
  });

  test('melebihi stok ditolak dengan sisa yang tepat, tanpa clamp', () async {
    await TempHive.product('a', stock: 3);
    final r = await checkout(_sale('op1', {'a': 5}));
    expect(r.getLeft().toNullable()!.message,
        'Stok Produk a tidak cukup. Sisa 3 barang.');
    expect(stockOf('a'), 3);
  });

  test('produk tanpa hitung stok boleh dijual, stok tidak berubah', () async {
    await TempHive.product('a', stock: 0, track: false);
    final r = await checkout(_sale('op1', {'a': 4}));
    expect(r.isRight(), isTrue);
    expect(stockOf('a'), 0);
    expect(HiveDatabase.transactionBox.values.single.items.single.stockDeducted,
        isFalse);
  });

  test('keranjang basi: stok dicek ulang dari data tersimpan', () async {
    await TempHive.product('a', stock: 5);
    // Another sale lowers stock after this cart was built.
    expect((await checkout(_sale('op1', {'a': 4}))).isRight(), isTrue);
    final r = await checkout(_sale('op2', {'a': 2}));
    expect(r.getLeft().toNullable()!.message, contains('Sisa 1 barang'));
    expect(stockOf('a'), 1);
  });

  test('kirim ganda dengan id yang sama hanya mencatat sekali', () async {
    await TempHive.product('a', stock: 10);
    final results = await Future.wait([
      checkout(_sale('op1', {'a': 2})),
      checkout(_sale('op1', {'a': 2}))
    ]);
    expect(results.every((r) => r.isRight()), isTrue);
    expect(HiveDatabase.transactionBox.length, 1);
    expect(stockOf('a'), 8);
    expect(HiveDatabase.settingsBox.get('invoice_counter'), 1);
  });

  test('kasbon tercatat bersama penjualan', () async {
    await TempHive.product('a');
    final r = await checkout(_sale('op1', {'a': 2},
        method: PaymentMethod.kasbon, cash: 0, customer: 'Bu Ani'));
    expect(r.isRight(), isTrue);
    final debt = HiveDatabase.debtBox.values.single;
    expect(debt.customerName, 'Bu Ani');
    expect(debt.amount, 10000);
    expect(debt.transactionId, 'op1');
  });

  test('validasi pembayaran sebelum menyentuh data', () async {
    await TempHive.product('a');
    final short = await checkout(_sale('op1', {'a': 2}, cash: 5000));
    expect(short.getLeft().toNullable()!.message, 'Uang diterima kurang.');
    final noName = await checkout(
        _sale('op2', {'a': 1}, method: PaymentMethod.kasbon, cash: 0));
    expect(noName.isLeft(), isTrue);
    expect(HiveDatabase.transactionBox.isEmpty, isTrue);
    expect(stockOf('a'), 10);
  });

  test(
      'gagal simpan kasbon di tengah jalan lalu aplikasi mati: dipulihkan utuh',
      () async {
    await TempHive.product('a', stock: 10);
    final failing = OperationJournal(target: (name) {
      if (name == HiveDatabase.debtBoxName) throw StateError('disk penuh');
      return HiveDatabase.boxByName(name);
    });
    final r = await CompleteCheckoutUseCase(CheckoutRepositoryImpl(failing))(
        _sale('op1', {'a': 2},
            method: PaymentMethod.kasbon, cash: 0, customer: 'Bu Ani'));
    expect(r.isLeft(), isTrue, reason: 'kasir harus melihat kegagalan');
    expect(HiveDatabase.journalBox.length, 1,
        reason: 'operasi tercatat di jurnal');

    await db.restart();
    final recovered = await OperationJournal().recover();
    expect(recovered, 1);
    expect(HiveDatabase.transactionBox.length, 1);
    expect(HiveDatabase.debtBox.length, 1);
    expect(HiveDatabase.productBox.get('a')!.stock, 8);
    expect(HiveDatabase.journalBox.isEmpty, isTrue);
  });

  test('coba ulang setelah gagal tidak memotong stok dua kali', () async {
    await TempHive.product('a', stock: 10);
    var calls = 0;
    final flaky = OperationJournal(target: (name) {
      if (name == HiveDatabase.productBoxName && calls++ == 0) {
        throw StateError('gagal sekali');
      }
      return HiveDatabase.boxByName(name);
    });
    final repo = CheckoutRepositoryImpl(flaky);
    expect((await repo.commitSale(_sale('op1', {'a': 3}))).isLeft(), isTrue);
    final retry = await repo.commitSale(_sale('op1', {'a': 3}));
    expect(retry.isRight(), isTrue);
    expect(stockOf('a'), 7);
    expect(HiveDatabase.transactionBox.length, 1);
  });
}
