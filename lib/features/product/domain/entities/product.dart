import 'package:equatable/equatable.dart';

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
  });

  bool get hasWholesale => wholesaleMinQty > 1 && wholesalePrice > 0;
  bool get hasPack => packName.isNotEmpty && packSize > 1;

  /// Unit price applied for a cart line of [qty] units.
  double unitPriceFor(int qty) =>
      hasWholesale && qty >= wholesaleMinQty ? wholesalePrice : price;

  bool get hasCost => costPrice > 0;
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
      ];
}
