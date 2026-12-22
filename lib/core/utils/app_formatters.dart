import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class AppFormatters {
  static final NumberFormat _rupiah =
      NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  static final NumberFormat _number = NumberFormat.decimalPattern('id_ID');

  static String rupiah(num value) => _rupiah.format(value);

  static String number(num value) => _number.format(value);

  /// Short form for tight spaces: 1,2jt · 350rb.
  static String rupiahCompact(num value) {
    final v = value.abs();
    final sign = value < 0 ? '-' : '';
    if (v >= 1000000) {
      final s = (v / 1000000).toStringAsFixed(v >= 10000000 ? 0 : 1);
      return '${sign}Rp ${s.replaceAll('.', ',').replaceAll(',0', '')}jt';
    }
    if (v >= 1000) return '${sign}Rp ${(v / 1000).toStringAsFixed(0)}rb';
    return '${sign}Rp ${v.toStringAsFixed(0)}';
  }

  static String date(DateTime d) => DateFormat('d MMM yyyy', 'id_ID').format(d);

  static String dateTime(DateTime d) =>
      DateFormat('d MMM yyyy · HH:mm', 'id_ID').format(d);

  static String time(DateTime d) => DateFormat('HH:mm', 'id_ID').format(d);

  static String dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Hari ini';
    if (diff == 1) return 'Kemarin';
    return DateFormat('EEEE, d MMM yyyy', 'id_ID').format(d);
  }

  static final NumberFormat _kg = NumberFormat('#,##0.###', 'id_ID');

  /// Weight stored in grams, shown in kg: 250 → "0,25 kg".
  static String kg(int grams) => '${kgNumber(grams)} kg';

  /// The number alone, for an input field: 1250 → "1,25".
  static String kgNumber(int grams) => _kg.format(grams / 1000);

  /// Parses a typed weight in kg ("1,25", "0.5", "1/4", "¼") to grams.
  /// Null when it is not a positive weight.
  static int? parseKg(String text) {
    final t =
        text.trim().replaceAll(' ', '').toLowerCase().replaceAll('kg', '');
    const fractions = {'¼': 0.25, '½': 0.5, '¾': 0.75};
    double? v = fractions[t];
    final slash = RegExp(r'^(\d+)/(\d+)$').firstMatch(t);
    if (v == null && slash != null) {
      final d = int.parse(slash.group(2)!);
      if (d != 0) v = int.parse(slash.group(1)!) / d;
    }
    if (v == null && RegExp(r'^\d+([.,]\d+)?$').hasMatch(t)) {
      v = double.parse(t.replaceAll(',', '.'));
    }
    if (v == null) return null;
    final grams = (v * 1000).round();
    return grams > 0 ? grams : null;
  }

  /// Parses "50.000" → 50000.
  static double parseMoney(String text) =>
      double.tryParse(text.replaceAll('.', '').replaceAll(',', '').trim()) ?? 0;
}

/// Formats digits as Indonesian thousands while typing: 50000 → 50.000.
class ThousandsInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return newValue.copyWith(text: '');
    final formatted = AppFormatters.number(int.parse(digits));
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
