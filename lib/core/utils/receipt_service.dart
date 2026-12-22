import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../data/hive_database.dart';
import '../../features/shop/domain/entities/shop.dart';
import '../../features/transaction/domain/entities/transaction.dart';
import 'app_formatters.dart';
import 'printer_helper.dart';

/// Prints or shares the receipt of a saved transaction. A cancelled sale
/// gets a "DIBATALKAN" receipt so it cannot pass as proof of payment.
class ReceiptService {
  /// Characters per line on a 58 mm printer.
  static const width = 32;
  static const _divider = '--------------------------------';

  /// Returns null on success, otherwise a message for the user.
  static Future<String?> print(Transaction tx, Shop shop) async {
    final printer = PrinterHelper();
    if (!await printer.refreshConnection()) {
      final savedMac = HiveDatabase.settingsBox.get('printer_mac') as String?;
      if (savedMac == null) {
        return 'Printer belum diatur. Hubungkan di menu Lainnya → Printer.';
      }
      if (!await printer.connect(savedMac)) {
        return 'Printer tidak terhubung. Pastikan printer menyala & Bluetooth aktif.';
      }
    }
    if (!await printer.writeBytes(printBytes(tx, shop))) {
      return 'Struk gagal terkirim ke printer. Pastikan printer menyala, lalu coba lagi.';
    }
    return null;
  }

  static String _num(num v) => NumberFormat('#,##0', 'id_ID').format(v);

  /// Item lines of at most [width] characters. Usual case: qty, name,
  /// price and total on one line; amounts too wide for their 8-character
  /// columns (Rp 1 juta and up) go on a line of their own.
  /// A weighed line ([weight] like "0,25 kg") always uses the two-line
  /// layout: name, then weight @ price per kg and the total.
  static List<String> itemLines(
      String name, int qty, double price, double total,
      {String? weight}) {
    final p = _num(price), t = _num(total);
    final prefix = weight == null ? '${qty}x ' : '';
    if (weight == null &&
        p.length <= 8 &&
        t.length <= 8 &&
        prefix.length < 16) {
      final room = 16 - prefix.length;
      final head = name.length <= room ? name : name.substring(0, room);
      return [
        (prefix + head).padRight(16) + p.padLeft(8) + t.padLeft(8),
        ..._chunks(name.substring(head.length), prefix.length),
      ];
    }
    final at = weight == null ? '  @$p' : '  $weight @$p';
    return [
      ..._chunks(prefix + name, 0),
      if (at.length + 1 + t.length <= width)
        at + t.padLeft(width - at.length)
      else ...[at, t.padLeft(width)],
    ];
  }

  static List<String> _chunks(String text, int indent) {
    final room = width - indent;
    return [
      for (var i = 0; i < text.length; i += room)
        ' ' * indent +
            text.substring(i, i + room > text.length ? text.length : i + room),
    ];
  }

  static List<int> printBytes(Transaction tx, Shop shop) {
    final b = <int>[];
    void line(String s) => b
      ..addAll(EscPos.text(s))
      ..addAll(EscPos.lineFeed);
    void voidBanner() {
      b
        ..addAll(EscPos.alignCenter)
        ..addAll(EscPos.boldOn)
        ..addAll(EscPos.textLarge);
      line('DIBATALKAN');
      b
        ..addAll(EscPos.textNormal)
        ..addAll(EscPos.boldOff);
    }

    b.addAll(EscPos.init);
    if (tx.isVoided) voidBanner();
    b
      ..addAll(EscPos.alignCenter)
      ..addAll(EscPos.boldOn)
      ..addAll(EscPos.textLarge);
    line(shop.name.isEmpty ? 'Donkap POS' : shop.name);
    b
      ..addAll(EscPos.textNormal)
      ..addAll(EscPos.boldOff);
    for (final s in [shop.addressLine1, shop.addressLine2, shop.phoneNumber]) {
      if (s.isNotEmpty) line(s);
    }
    line(_divider);

    b.addAll(EscPos.alignLeft);
    if (tx.invoiceNumber.isNotEmpty) line('No: ${tx.invoiceNumber}');
    line(DateFormat('dd-MM-yyyy HH:mm').format(tx.createdAt));
    if (tx.customerName.isNotEmpty) line('Pelanggan: ${tx.customerName}');
    line(_divider);
    line('Item            Harga   Total');
    line(_divider);
    for (final i in tx.items) {
      itemLines(EscPos.ascii(i.productName), i.quantity, i.price, i.total,
              weight: i.byWeight ? i.qtyText : null)
          .forEach(line);
    }
    line(_divider);

    if (tx.discountAmount > 0) {
      line('Subtotal : Rp ${_num(tx.subtotal)}');
      line('Diskon   : Rp ${_num(tx.discountAmount)}');
    }
    b
      ..addAll(EscPos.alignRight)
      ..addAll(EscPos.boldOn);
    line('TOTAL: Rp ${_num(tx.totalAmount)}');
    b
      ..addAll(EscPos.boldOff)
      ..addAll(EscPos.alignLeft);
    line('Pembayaran: ${tx.paymentMethod.label}');
    if (tx.paymentMethod == PaymentMethod.cash) {
      line('Diterima : Rp ${_num(tx.cashReceived)}');
      b.addAll(EscPos.boldOn);
      line('Kembalian: Rp ${_num(tx.change.clamp(0, double.infinity))}');
      b.addAll(EscPos.boldOff);
    }

    if (tx.isVoided) {
      line(_divider);
      line('Dibatalkan '
          '${DateFormat('dd-MM-yyyy HH:mm').format(tx.voidedAt!)}');
      if (tx.voidReason.isNotEmpty) line('Alasan: ${tx.voidReason}');
      line('Dikembalikan: Rp ${_num(tx.refundAmount)}');
      voidBanner();
    } else {
      b.addAll(EscPos.lineFeed);
      b.addAll(EscPos.alignCenter);
      line(shop.footerText);
    }
    b.addAll([...EscPos.lineFeed, ...EscPos.lineFeed, ...EscPos.lineFeed]);
    return b;
  }

  static String shareText(Transaction tx, Shop shop) {
    final fmt = AppFormatters.rupiah;
    const sep = '────────────────────────';
    final buf = StringBuffer();
    if (tx.isVoided) {
      buf.writeln('❌ *TRANSAKSI DIBATALKAN*');
      buf.writeln('Bukan bukti pembayaran');
      buf.writeln(sep);
    }
    if (shop.name.isNotEmpty) {
      buf.writeln('🧾 *${shop.name.toUpperCase()}*');
      if (shop.addressLine1.isNotEmpty) buf.writeln(shop.addressLine1);
      if (shop.addressLine2.isNotEmpty) buf.writeln(shop.addressLine2);
      if (shop.phoneNumber.isNotEmpty) buf.writeln(shop.phoneNumber);
      buf.writeln(sep);
    }
    if (tx.invoiceNumber.isNotEmpty) buf.writeln('No: ${tx.invoiceNumber}');
    buf.writeln(DateFormat('dd/MM/yyyy HH:mm').format(tx.createdAt));
    if (tx.customerName.isNotEmpty) {
      buf.writeln('Pelanggan: ${tx.customerName}');
    }
    buf.writeln(sep);
    for (final item in tx.items) {
      if (item.byWeight) {
        buf.writeln(item.productName);
        buf.writeln(
            '    ${item.qtyText} × ${fmt(item.price)}/kg = ${fmt(item.total)}');
      } else {
        buf.writeln('${item.quantity}x ${item.productName}');
        buf.writeln('    ${fmt(item.price)} = ${fmt(item.total)}');
      }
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
    if (tx.isVoided) {
      buf.writeln(sep);
      buf.writeln(
          '*DIBATALKAN* ${DateFormat('dd/MM/yyyy HH:mm').format(tx.voidedAt!)}');
      if (tx.voidReason.isNotEmpty) buf.writeln('Alasan: ${tx.voidReason}');
      buf.writeln('Dikembalikan: ${fmt(tx.refundAmount)}');
    } else if (shop.footerText.isNotEmpty) {
      buf.writeln(sep);
      buf.writeln(shop.footerText);
    }
    return buf.toString();
  }

  static Future<void> share(Transaction tx, Shop shop) =>
      Share.share(shareText(tx, shop),
          subject: tx.isVoided
              ? 'Struk ${tx.invoiceNumber} (DIBATALKAN)'
              : 'Struk ${tx.invoiceNumber}');
}
