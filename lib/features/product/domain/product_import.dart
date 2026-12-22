import 'package:uuid/uuid.dart';

import 'entities/product.dart';

enum ImportAction { create, update, skip, invalid }

/// Column titles of the template. Matching ignores case and extra spaces.
class ImportColumns {
  static const name = 'Nama Barang';
  static const barcode = 'Barcode';
  static const category = 'Kategori';
  static const cost = 'Harga Modal';
  static const price = 'Harga Jual';
  static const stock = 'Stok';
  static const unit = 'Satuan';
  static const wsPrice = 'Harga Grosir';
  static const wsMin = 'Minimal Grosir';

  static const all = [
    name,
    barcode,
    category,
    cost,
    price,
    stock,
    unit,
    wsPrice,
    wsMin
  ];
  static const required = [name, price];
}

class ImportRow {
  /// Row number as the spreadsheet shows it (header is row 1).
  final int line;
  final Map<String, String> cells;
  final List<String> errors;

  /// Existing product with the same barcode (or, without barcode, the same
  /// name).
  final Product? match;
  final ImportAction action;

  /// What will be saved: the new product, or the match with the file's
  /// filled-in cells applied. Null for skipped and invalid rows.
  final Product? result;

  const ImportRow({
    required this.line,
    required this.cells,
    required this.errors,
    required this.match,
    required this.action,
    required this.result,
  });

  String get name => cells[ImportColumns.name] ?? '';
}

/// Plan for importing products from a spreadsheet. Nothing is saved here:
/// the user sees the plan, then the rows with [ImportAction.create] and
/// [ImportAction.update] are committed together.
///
/// Rules (docs/PRODUCT_IMPORT.md):
/// - a row matches an existing product by barcode (product or unit
///   barcode); without barcode, by exact name (case ignored);
/// - matched rows are updated only when [updateExisting] is on, otherwise
///   skipped — never overwritten silently;
/// - on update only filled-in cells change the product;
/// - an empty "Stok" cell means stock is not counted for a new product;
/// - a barcode or name used twice in the file makes both rows invalid.
class ImportPlan {
  final List<String> missingColumns;
  final List<String> unknownColumns;
  final List<ImportRow> rows;

  const ImportPlan(
      {this.missingColumns = const [],
      this.unknownColumns = const [],
      this.rows = const []});

  int count(ImportAction a) => rows.where((r) => r.action == a).length;
  List<ImportRow> get toSave => rows
      .where((r) =>
          r.action == ImportAction.create || r.action == ImportAction.update)
      .toList();

  static String _key(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  factory ImportPlan.build(
    List<List<String>> table,
    List<Product> existing, {
    required bool updateExisting,
    String Function()? newId,
  }) {
    final id = newId ?? () => const Uuid().v4();
    final headerIndex =
        table.indexWhere((r) => r.any((c) => c.trim().isNotEmpty));
    if (headerIndex < 0) {
      return const ImportPlan(missingColumns: ImportColumns.required);
    }
    final header = table[headerIndex];
    final columnOf = <String, int>{};
    final unknown = <String>[];
    for (final (i, h) in header.indexed) {
      if (h.trim().isEmpty) continue;
      final col =
          ImportColumns.all.where((c) => _key(c) == _key(h)).firstOrNull;
      if (col == null) {
        unknown.add(h.trim());
      } else {
        columnOf.putIfAbsent(col, () => i);
      }
    }
    final missing =
        ImportColumns.required.where((c) => !columnOf.containsKey(c)).toList();
    if (missing.isNotEmpty) {
      return ImportPlan(missingColumns: missing, unknownColumns: unknown);
    }

    final raw = <(int, Map<String, String>)>[];
    for (var r = headerIndex + 1; r < table.length; r++) {
      final row = table[r];
      final cells = {
        for (final e in columnOf.entries)
          e.key: e.value < row.length ? row[e.value].trim() : '',
      };
      if (cells.values.every((v) => v.isEmpty)) continue;
      raw.add((r + 1, cells));
    }

    final barcodeCount = <String, int>{};
    final nameCount = <String, int>{};
    for (final (_, c) in raw) {
      final b = c[ImportColumns.barcode] ?? '';
      if (b.isNotEmpty) barcodeCount.update(b, (n) => n + 1, ifAbsent: () => 1);
      if (b.isEmpty) {
        final n = _key(c[ImportColumns.name] ?? '');
        if (n.isNotEmpty) nameCount.update(n, (k) => k + 1, ifAbsent: () => 1);
      }
    }

    final rows = <ImportRow>[];
    for (final (line, c) in raw) {
      final errors = <String>[];
      String cell(String col) => c[col] ?? '';
      final name = cell(ImportColumns.name);
      final barcode = cell(ImportColumns.barcode);

      double? money(String col) {
        final v = cell(col);
        if (v.isEmpty) return null;
        final n = parseNumber(v);
        if (n == null || n < 0 || n != n.roundToDouble()) {
          errors.add('$col "$v" bukan angka rupiah');
          return null;
        }
        return n;
      }

      int? count(String col) {
        final v = cell(col);
        if (v.isEmpty) return null;
        final n = parseNumber(v);
        if (n == null || n < 0 || n != n.roundToDouble()) {
          errors.add('$col "$v" harus angka bulat ≥ 0');
          return null;
        }
        return n.toInt();
      }

      if (name.isEmpty) errors.add('Nama Barang kosong');
      final price = money(ImportColumns.price);
      final cost = money(ImportColumns.cost);
      final wsPrice = money(ImportColumns.wsPrice);
      final wsMin = count(ImportColumns.wsMin);

      if (barcode.isNotEmpty && (barcodeCount[barcode] ?? 0) > 1) {
        errors.add('Barcode $barcode dipakai lebih dari satu baris');
      }
      if (barcode.isEmpty && (nameCount[_key(name)] ?? 0) > 1) {
        errors.add('Nama sama di beberapa baris tanpa barcode');
      }

      Product? match;
      if (barcode.isNotEmpty) {
        match = existing.where((p) => p.barcode == barcode).firstOrNull;
        final unitOwner = existing
            .where(
                (p) => p.barcode != barcode && p.allBarcodes.contains(barcode))
            .firstOrNull;
        if (match == null && unitOwner != null) {
          errors.add(
              'Barcode $barcode sudah dipakai satuan dari ${unitOwner.name}');
        }
      } else if (name.isNotEmpty) {
        match = existing.where((p) => _key(p.name) == _key(name)).firstOrNull;
      }

      // An existing weight product keeps its stock in grams: the sheet gives kg.
      final int? stock;
      if (match != null && match.soldByWeight) {
        final v = cell(ImportColumns.stock);
        final kg = v.isEmpty ? null : parseNumber(v);
        if (v.isNotEmpty && (kg == null || kg < 0)) {
          errors.add('${ImportColumns.stock} "$v" harus berat dalam kg ≥ 0');
        }
        stock = kg == null || kg < 0 ? null : (kg * Product.gramsPerKg).round();
      } else {
        stock = count(ImportColumns.stock);
      }

      if (match == null && price == null && cell(ImportColumns.price).isEmpty) {
        errors.add('Harga Jual kosong');
      }
      final finalPrice = price ?? match?.price ?? 0;
      if (price != null && price <= 0) errors.add('Harga Jual harus > 0');
      if (cell(ImportColumns.wsPrice).isEmpty !=
          cell(ImportColumns.wsMin).isEmpty) {
        errors.add('Isi Harga Grosir dan Minimal Grosir bersama');
      }
      if (wsMin != null && wsMin < 2) errors.add('Minimal Grosir minimal 2');
      if (wsPrice != null && finalPrice > 0 && wsPrice >= finalPrice) {
        errors.add('Harga Grosir harus di bawah Harga Jual');
      }

      ImportAction action;
      Product? result;
      if (errors.isNotEmpty) {
        action = ImportAction.invalid;
      } else if (match != null && !updateExisting) {
        action = ImportAction.skip;
      } else {
        final base = match ??
            Product(
                id: id(),
                name: name,
                barcode: barcode,
                price: finalPrice,
                trackStock: false);
        result = base.copyWith(
          name: name,
          barcode: barcode.isEmpty ? null : barcode,
          price: price,
          costPrice: cost,
          category: cell(ImportColumns.category).isEmpty
              ? null
              : cell(ImportColumns.category),
          unit: cell(ImportColumns.unit).isEmpty
              ? null
              : cell(ImportColumns.unit),
          stock: stock,
          trackStock: stock == null ? null : true,
          wholesalePrice: wsPrice,
          wholesaleMinQty: wsMin,
        );
        action = match == null ? ImportAction.create : ImportAction.update;
      }
      rows.add(ImportRow(
          line: line,
          cells: c,
          errors: errors,
          match: match,
          action: action,
          result: result));
    }
    return ImportPlan(unknownColumns: unknown, rows: rows);
  }

  /// Reads "50000", "50.000", "50,000", "Rp 50.000", "12.5" (decimal point
  /// only when followed by 1–2 digits). Null when not a number.
  static double? parseNumber(String text) {
    var t = text.replaceAll(RegExp(r'[Rr][Pp]\.?'), '').replaceAll(' ', '');
    if (t.isEmpty) return null;
    if (RegExp(r'^-?\d+$').hasMatch(t)) return double.parse(t);
    if (RegExp(r'^-?\d+[.,]\d{1,2}$').hasMatch(t)) {
      return double.parse(t.replaceAll(',', '.'));
    }
    if (RegExp(r'^-?\d{1,3}([.,]\d{3})+$').hasMatch(t)) {
      return double.parse(t.replaceAll(RegExp('[.,]'), ''));
    }
    return null;
  }
}
