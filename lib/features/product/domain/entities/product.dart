import 'package:equatable/equatable.dart';

import '../../../../core/utils/app_constants.dart';
import '../../../../core/utils/app_formatters.dart';

/// A bigger unit of the same product (Pak, Dus, Renteng…). Stock is always
/// kept in the base unit: selling 1 Dus of [size] 40 deducts 40.
class ProductUnit extends Equatable {
  static const presets = ['Pak', 'Dus', 'Renteng', 'Lusin', 'Karton', 'Bal'];

  final String name;
  final int size;

  /// Own barcode printed on the unit; scanning it adds [size] base units.
  final String barcode;

  /// Price of one whole unit. 0 = no special price (base price × size).
  final double price;

  const ProductUnit({
    required this.name,
    required this.size,
    this.barcode = '',
    this.price = 0,
  });

  bool get isValid => name.trim().isNotEmpty && size > 1;

  Map<String, Object> toMap() =>
      {'name': name, 'size': size, 'barcode': barcode, 'price': price};

  static ProductUnit fromMap(Map m) => ProductUnit(
        name: '${m['name'] ?? ''}',
        size: (m['size'] as num?)?.toInt() ?? 0,
        barcode: '${m['barcode'] ?? ''}',
        price: (m['price'] as num?)?.toDouble() ?? 0,
      );

  @override
  List<Object?> get props => [name, size, barcode, price];
}

class Product extends Equatable {
  final String id;
  final String name;
  final String barcode;
  final double price;
  final int stock;
  final String category;

  /// Harga modal per unit. 0 means not filled in yet.
  final double costPrice;

  /// Harga grosir: [wholesalePrice] per unit once a line reaches
  /// [wholesaleMinQty] units. 0 = no wholesale tier.
  final int wholesaleMinQty;
  final double wholesalePrice;

  /// Bigger selling/buying unit, e.g. "Dus" containing [packSize] units.
  /// Empty name or size <= 1 = no pack unit.
  final String packName;
  final int packSize;

  /// When false the product is sold without counting stock (stock is not
  /// checked or deducted). See docs/DATA_MIGRATION.md for legacy products.
  final bool trackStock;

  /// Base unit name (stock unit). Empty = "pcs".
  final String unit;

  /// Bigger units. Empty for products from before multi-unit; those still
  /// get their legacy [packName]/[packSize] through [units].
  final List<ProductUnit> extraUnits;

  /// Sold by weight (beras, telur kiloan…): [stock] and cart quantities are
  /// grams, [price] and [costPrice] are per kg, line totals round to
  /// Rp 100. Weight products have no grosir tier and no extra units.
  final bool soldByWeight;

  /// Shown as a quick button on the Kasir screen (items without barcode).
  final bool quickButton;

  const Product({
    required this.id,
    required this.name,
    required this.barcode,
    required this.price,
    this.stock = 0,
    this.category = '',
    this.costPrice = 0,
    this.wholesaleMinQty = 0,
    this.wholesalePrice = 0,
    this.packName = '',
    this.packSize = 0,
    this.trackStock = true,
    this.unit = '',
    this.extraUnits = const [],
    this.soldByWeight = false,
    this.quickButton = false,
  });

  /// Base units (grams) per kg.
  static const gramsPerKg = 1000;

  /// How many base units [price] and [costPrice] are for: 1000 grams for a
  /// weight product, otherwise 1.
  int get priceBasis => soldByWeight ? gramsPerKg : 1;

  String get unitLabel =>
      soldByWeight ? 'kg' : (unit.trim().isEmpty ? 'pcs' : unit.trim());

  /// [qty] base units as shown to people: "0,25 kg" or "3".
  String qtyText(int qty) => soldByWeight ? AppFormatters.kg(qty) : '$qty';

  /// "0,25 kg" or "3 pcs".
  String qtyWithUnit(int qty) =>
      soldByWeight ? AppFormatters.kg(qty) : '$qty $unitLabel';

  /// [qty] for an input field: "1,25" (kg) or "3".
  String qtyInput(int qty) =>
      soldByWeight ? AppFormatters.kgNumber(qty) : '$qty';

  /// Typed quantity in base units: kg for a weight product ("1,25" →
  /// 1250 g), whole units otherwise. Null when not a number.
  int? parseQty(String text) => soldByWeight
      ? (text.trim() == '0' ? 0 : AppFormatters.parseKg(text))
      : int.tryParse(text.trim());

  /// Rounds a weight-product total to the nearest Rp 100 (half up).
  static double roundTo100(double v) => (v / 100).round() * 100.0;

  /// Grams that cost [amount] rupiah ("beli telur 10 ribu"). Prefers a
  /// weight whose rounded total is exactly [amount], so the customer pays
  /// what they asked for.
  int gramsForAmount(double amount) {
    if (!soldByWeight || price <= 0 || amount <= 0) return 0;
    final exact = amount * gramsPerKg / price;
    final g0 = exact.round();
    if (lineTotal(g0) == amount) return g0;
    for (var d = 1; d <= gramsPerKg; d++) {
      for (final g in [g0 - d, g0 + d]) {
        if (g > 0 && lineTotal(g) == amount) return g;
      }
    }
    return g0;
  }

  List<ProductUnit> get units => soldByWeight
      ? const []
      : extraUnits.isNotEmpty
      ? extraUnits
      : hasPack
          ? [ProductUnit(name: packName, size: packSize)]
          : const [];

  /// Base units added by scanning [code]: 1 for the product's own barcode,
  /// the unit size for a unit barcode, null when the code is not this
  /// product's.
  int? quantityForBarcode(String code) {
    if (code.isEmpty) return null;
    if (barcode == code) return 1;
    return units.where((u) => u.barcode == code).firstOrNull?.size;
  }

  Iterable<String> get allBarcodes =>
      [barcode, ...units.map((u) => u.barcode)].where((b) => b.isNotEmpty);

  /// Whole-rupiah total for [qty] base units: whole priced units first
  /// (largest first), the rest at [unitPriceFor]. Never more than the
  /// plain per-unit price, so a unit price can only make it cheaper.
  double lineTotal(int qty) {
    if (soldByWeight) return roundTo100(price * qty / gramsPerKg);
    final plain = unitPriceFor(qty) * qty;
    final priced = units.where((u) => u.price > 0 && u.size > 1).toList()
      ..sort((a, b) => b.size.compareTo(a.size));
    if (priced.isEmpty) return plain;
    var rest = qty;
    var total = 0.0;
    for (final u in priced) {
      final n = rest ~/ u.size;
      total += n * u.price;
      rest -= n * u.size;
    }
    total += unitPriceFor(qty) * rest;
    return total < plain ? total : plain;
  }

  bool get hasWholesale =>
      !soldByWeight && wholesaleMinQty > 1 && wholesalePrice > 0;
  bool get hasPack => packName.isNotEmpty && packSize > 1;

  /// Unit price applied for a cart line of [qty] units.
  double unitPriceFor(int qty) =>
      hasWholesale && qty >= wholesaleMinQty ? wholesalePrice : price;

  bool get hasCost => costPrice > 0;
  bool get isOutOfStock => trackStock && stock <= 0;
  bool get isLowStock =>
      trackStock && stock <= AppConstants.lowStockThreshold * priceBasis;
  double get margin => price - costPrice;
  double get marginPercent => price > 0 ? margin / price * 100 : 0;

  Product copyWith({
    String? name,
    String? barcode,
    double? price,
    int? stock,
    String? category,
    double? costPrice,
    int? wholesaleMinQty,
    double? wholesalePrice,
    String? packName,
    int? packSize,
    bool? trackStock,
    String? unit,
    List<ProductUnit>? extraUnits,
    bool? soldByWeight,
    bool? quickButton,
  }) {
    return Product(
      id: id,
      name: name ?? this.name,
      barcode: barcode ?? this.barcode,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      category: category ?? this.category,
      costPrice: costPrice ?? this.costPrice,
      wholesaleMinQty: wholesaleMinQty ?? this.wholesaleMinQty,
      wholesalePrice: wholesalePrice ?? this.wholesalePrice,
      packName: packName ?? this.packName,
      packSize: packSize ?? this.packSize,
      trackStock: trackStock ?? this.trackStock,
      unit: unit ?? this.unit,
      extraUnits: extraUnits ?? this.extraUnits,
      soldByWeight: soldByWeight ?? this.soldByWeight,
      quickButton: quickButton ?? this.quickButton,
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        barcode,
        price,
        stock,
        category,
        costPrice,
        wholesaleMinQty,
        wholesalePrice,
        packName,
        packSize,
        trackStock,
        unit,
        extraUnits,
        soldByWeight,
        quickButton,
      ];
}
