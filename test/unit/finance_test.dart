import 'package:billing_app/core/utils/app_formatters.dart';
import 'package:billing_app/features/expense/domain/entities/expense.dart';
import 'package:billing_app/features/expense/presentation/bloc/expense_bloc.dart';
import 'package:billing_app/features/purchase/domain/entities/purchase.dart';
import 'package:billing_app/features/purchase/presentation/bloc/purchase_bloc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  test('total pengeluaran per periode (batas akhir tidak termasuk)', () {
    final s = ExpenseState(expenses: [
      Expense(id: '1', category: 'Gaji', amount: 1000000, date: DateTime(2026, 3, 1)),
      Expense(id: '2', category: 'Sewa', amount: 500000, date: DateTime(2026, 3, 31, 23)),
      Expense(id: '3', category: 'Sewa', amount: 700000, date: DateTime(2026, 4, 1)),
    ]);
    expect(s.totalBetween(DateTime(2026, 3), DateTime(2026, 4)), 1500000);
  });

  test('total barang masuk & daftar supplier unik', () {
    final p = Purchase(id: '1', supplier: 'Grosir Jaya', createdAt: DateTime(2026), items: const [
      PurchaseItem(productId: 'a', productName: 'A', quantity: 40, unitCost: 2800),
      PurchaseItem(productId: 'b', productName: 'B', quantity: 2, unitCost: 0),
    ]);
    expect(p.total, 112000);
    expect(p.itemCount, 42);
    final s = PurchaseState(purchases: [
      p,
      Purchase(id: '2', supplier: 'grosir jaya', createdAt: DateTime(2026), items: const []),
      Purchase(id: '3', createdAt: DateTime(2026), items: const []),
    ]);
    expect(s.suppliers, ['Grosir Jaya']);
  });

  group('Input rupiah', () {
    test('parseMoney membaca format ribuan', () {
      expect(AppFormatters.parseMoney('50.000'), 50000);
      expect(AppFormatters.parseMoney(''), 0);
    });

    test('ThousandsInputFormatter menambahkan titik', () {
      final out = ThousandsInputFormatter().formatEditUpdate(
          TextEditingValue.empty, const TextEditingValue(text: '1250000'));
      expect(out.text, '1.250.000');
    });

    test('rupiah tanpa desimal', () {
      expect(AppFormatters.rupiah(15000), contains('15.000'));
      expect(AppFormatters.rupiah(15000), isNot(contains(',')));
    });
  });
}
