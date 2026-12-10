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

  const Product({
    required this.id,
    required this.name,
    required this.barcode,
    required this.price,
    this.stock = 0,
    this.category = '',
    this.costPrice = 0,
  });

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
  }) {
    return Product(
      id: id,
      name: name ?? this.name,
      barcode: barcode ?? this.barcode,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      category: category ?? this.category,
      costPrice: costPrice ?? this.costPrice,
    );
  }

  @override
  List<Object?> get props =>
      [id, name, barcode, price, stock, category, costPrice];
}
