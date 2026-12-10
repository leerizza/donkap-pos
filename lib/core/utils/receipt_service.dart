import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../data/hive_database.dart';
import '../../features/shop/domain/entities/shop.dart';
import '../../features/transaction/domain/entities/transaction.dart';
import 'app_formatters.dart';
import 'printer_helper.dart';

/// Prints or shares the receipt of a saved transaction.
class ReceiptService {
  /// Returns null on success, otherwise a message for the user.
  static Future<String?> print(Transaction tx, Shop shop) async {
    final printer = PrinterHelper();
    if (!printer.isConnected) {
      final savedMac = HiveDatabase.settingsBox.get('printer_mac') as String?;
      if (savedMac == null) {
        return 'Printer belum diatur. Hubungkan di menu Lainnya → Printer.';
      }
      if (!await printer.connect(savedMac)) {
        return 'Printer tidak terhubung. Pastikan printer menyala & Bluetooth aktif.';
      }
    }
    try {
      await printer.printReceipt(
        shopName: shop.name.isEmpty ? 'Donkap POS' : shop.name,
        address1: shop.addressLine1,
        address2: shop.addressLine2,
        phone: shop.phoneNumber,
        footer: shop.footerText,
        items: tx.items
            .map((i) => {
                  'name': i.productName,
                  'qty': i.quantity,
                  'price': i.price,
                  'total': i.total,
                })
            .toList(),
        total: tx.totalAmount,
        subtotal: tx.subtotal,
        discountAmount: tx.discountAmount,
        invoiceNumber: tx.invoiceNumber,
        paymentMethod: tx.paymentMethod.label,
        cashReceived: tx.cashReceived,
        change: tx.change.clamp(0, double.infinity),
        date: tx.createdAt,
        customerName: tx.customerName,
      );
      return null;
    } catch (e) {
      return 'Gagal mencetak: $e';
    }
  }

  static Future<void> share(Transaction tx, Shop shop) async {
    final fmt = AppFormatters.rupiah;
    const sep = '────────────────────────';
    final buf = StringBuffer();
    if (shop.name.isNotEmpty) {
      buf.writeln('🧾 *${shop.name.toUpperCase()}*');
      if (shop.addressLine1.isNotEmpty) buf.writeln(shop.addressLine1);
      if (shop.addressLine2.isNotEmpty) buf.writeln(shop.addressLine2);
      if (shop.phoneNumber.isNotEmpty) buf.writeln(shop.phoneNumber);
      buf.writeln(sep);
    }
    if (tx.invoiceNumber.isNotEmpty) buf.writeln('No: ${tx.invoiceNumber}');
    buf.writeln(DateFormat('dd/MM/yyyy HH:mm').format(tx.createdAt));
    if (tx.customerName.isNotEmpty) buf.writeln('Pelanggan: ${tx.customerName}');
    buf.writeln(sep);
    for (final item in tx.items) {
      buf.writeln('${item.quantity}x ${item.productName}');
      buf.writeln('    ${fmt(item.price)} = ${fmt(item.total)}');
    }
    buf.writeln(sep);
    if (tx.discountAmount > 0) {
      buf.writeln('Subtotal : ${fmt(tx.subtotal)}');
      buf.writeln('Diskon   : -${fmt(tx.discountAmount)}');
    }
    buf.writeln('*TOTAL: ${fmt(tx.totalAmount)}*');
    buf.writeln('Pembayaran: ${tx.paymentMethod.label}');
    if (tx.paymentMethod == PaymentMethod.cash) {
      buf.writeln('Diterima : ${fmt(tx.cashReceived)}');
      buf.writeln('Kembalian: ${fmt(tx.change.clamp(0, double.infinity))}');
    }
    if (shop.footerText.isNotEmpty) {
      buf.writeln(sep);
      buf.writeln(shop.footerText);
    }
    await Share.share(buf.toString(), subject: 'Struk ${tx.invoiceNumber}');
  }
}
