import 'package:hive/hive.dart';
import '../../domain/entities/product.dart';

part 'product_model.g.dart';

@HiveType(typeId: 0)
class ProductModel extends Product {
  @override
  @HiveField(0)
  final String id;
  @override
  @HiveField(1)
  final String name;
  @override
  @HiveField(2)
  final String barcode;
  @override
  @HiveField(3)
  final double price;
  @override
  @HiveField(4)
  final int stock;
  @override
  @HiveField(5)
  final String category;
  @override
  @HiveField(6, defaultValue: 0.0)
  final double costPrice;
  @override
  @HiveField(7, defaultValue: 0)
  final int wholesaleMinQty;
  @override
  @HiveField(8, defaultValue: 0.0)
  final double wholesalePrice;
  @override
  @HiveField(9, defaultValue: '')
  final String packName;
  @override
  @HiveField(10, defaultValue: 0)
  final int packSize;

  /// Null for products saved before stock tracking existed; resolved once by
  /// [StockTrackingMigration] (stock > 0 → tracked), see DATA_MIGRATION.md.
  @HiveField(11)
  final bool? trackStockRaw;

  @override
  @HiveField(12, defaultValue: '')
  final String unit;

  /// [ProductUnit.toMap] list; null for products without extra units.
  @HiveField(13)
  final List? unitsRaw;

  @override
  @HiveField(14, defaultValue: false)
  final bool soldByWeight;

  @override
  @HiveField(15, defaultValue: false)
  final bool quickButton;

  ProductModel({
    required this.id,
    required this.name,
    required this.barcode,
    required this.price,
    required this.stock,
    this.category = '',
    this.costPrice = 0,
    this.wholesaleMinQty = 0,
    this.wholesalePrice = 0,
    this.packName = '',
    this.packSize = 0,
    this.trackStockRaw,
    this.unit = '',
    this.unitsRaw,
    this.soldByWeight = false,
    this.quickButton = false,
  }) : super(
          id: id,
          name: name,
          barcode: barcode,
          price: price,
          stock: stock,
          category: category,
          costPrice: costPrice,
          wholesaleMinQty: wholesaleMinQty,
          wholesalePrice: wholesalePrice,
          packName: packName,
          packSize: packSize,
          trackStock: trackStockRaw ?? stock > 0,
          unit: unit,
          extraUnits: [
            for (final m in unitsRaw ?? const [])
              if (m is Map) ProductUnit.fromMap(m)
          ],
          soldByWeight: soldByWeight,
          quickButton: quickButton,
        );

  factory ProductModel.fromEntity(Product product) {
    return ProductModel(
      id: product.id,
      name: product.name,
      barcode: product.barcode,
      price: product.price,
      stock: product.stock,
      category: product.category,
      costPrice: product.costPrice,
      wholesaleMinQty: product.wholesaleMinQty,
      wholesalePrice: product.wholesalePrice,
      packName: product.packName,
      packSize: product.packSize,
      trackStockRaw: product.trackStock,
      unit: product.unit,
      unitsRaw: product.extraUnits.isEmpty
          ? null
          : [for (final u in product.extraUnits) u.toMap()],
      soldByWeight: product.soldByWeight,
      quickButton: product.quickButton,
    );
  }
}
