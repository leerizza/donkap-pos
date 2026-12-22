import 'package:billing_app/core/utils/printer_helper.dart';
import 'package:billing_app/core/utils/receipt_service.dart';
import 'package:billing_app/features/shop/domain/entities/shop.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction.dart';
import 'package:billing_app/features/transaction/domain/entities/transaction_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Transaction _tx({DateTime? voidedAt}) => Transaction(
      id: '1',
      invoiceNumber: 'INV-0007',
      createdAt: DateTime(2026, 1, 1, 9),
      items: const [
        TransactionItem(
            productId: 'a',
            productName: 'Beras Premium 25kg',
            price: 350000,
            quantity: 5,
            total: 1750000),
      ],
      totalAmount: 1750000,
      paymentMethod: PaymentMethod.cash,
      cashReceived: 1750000,
      voidedAt: voidedAt,
      voidReason: voidedAt == null ? '' : 'salah input',
      refundAmount: voidedAt == null ? 0 : 1750000,
    );

String _printed(Transaction tx) =>
    String.fromCharCodes(ReceiptService.printBytes(tx, const Shop()));

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  group('baris item struk', () {
    test('harga biasa tetap satu baris 32 karakter', () {
      final lines = ReceiptService.itemLines('Indomie Goreng', 2, 3500, 7000);
      expect(lines, ['2x Indomie Goren   3.500   7.000', '   g']);
      expect(lines.every((l) => l.length <= 32), isTrue);
    });

    test('total Rp 1 juta ke atas tidak melebihi lebar kertas', () {
      final lines =
          ReceiptService.itemLines('Beras Premium 25kg', 5, 350000, 1750000);
      expect(lines.every((l) => l.length <= ReceiptService.width), isTrue,
          reason: lines.join('\n'));
      expect(lines.join('\n'), contains('1.750.000'));
      expect(lines.join('\n'), contains('350.000'));
    });

    test('harga dan total puluhan juta tetap muat', () {
      final lines = ReceiptService.itemLines(
          'Kulkas Dua Pintu Ukuran Besar', 120, 12500000, 1500000000);
      expect(lines.every((l) => l.length <= 32), isTrue,
          reason: lines.join('\n'));
      expect(lines.join(), contains('1.500.000.000'));
    });
  });

  test('huruf di luar ASCII diganti agar tidak tercetak acak', () {
    expect(EscPos.ascii('Café — 2×'), 'Cafe - 2x');
    expect(EscPos.ascii('Kopi ☕'), 'Kopi ?');
    expect(EscPos.text('Teh 🍵').every((b) => b < 128), isTrue);
  });

  test('semua byte struk adalah 1 byte', () {
    expect(ReceiptService.printBytes(_tx(), const Shop()).every((b) => b < 256),
        isTrue);
  });

  test('struk transaksi batal ditandai DIBATALKAN', () {
    final normal = _tx();
    final voided = _tx(voidedAt: DateTime(2026, 1, 1, 10));
    expect(_printed(normal), isNot(contains('DIBATALKAN')));
    expect(_printed(voided), contains('DIBATALKAN'));
    expect(_printed(voided), contains('Alasan: salah input'));
    expect(ReceiptService.shareText(normal, const Shop()),
        isNot(contains('DIBATALKAN')));
    final shared = ReceiptService.shareText(voided, const Shop());
    expect(shared, contains('TRANSAKSI DIBATALKAN'));
    expect(shared, contains('Bukan bukti pembayaran'));
  });
}
