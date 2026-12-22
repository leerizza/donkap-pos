import 'package:hive/hive.dart';
import '../../domain/entities/purchase.dart';

part 'purchase_model.g.dart';

@HiveType(typeId: 8)
class PurchaseItemModel extends PurchaseItem {
  @override
  @HiveField(0)
  final String productId;
  @override
  @HiveField(1)
  final String productName;
  @override
  @HiveField(2)
  final int quantity;
  @override
  @HiveField(3)
  final double unitCost;
  @override
  @HiveField(4, defaultValue: 1)
  final int priceBasis;

  const PurchaseItemModel({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitCost,
    this.priceBasis = 1,
  }) : super(
          productId: productId,
          productName: productName,
          quantity: quantity,
          unitCost: unitCost,
          priceBasis: priceBasis,
        );

  factory PurchaseItemModel.fromEntity(PurchaseItem i) => PurchaseItemModel(
        productId: i.productId,
        productName: i.productName,
        quantity: i.quantity,
        unitCost: i.unitCost,
        priceBasis: i.priceBasis,
      );
}

@HiveType(typeId: 7)
class PurchaseModel extends Purchase {
  @override
  @HiveField(0)
  final String id;
  @override
  @HiveField(1)
  final String supplier;
  @HiveField(2)
  final int createdAtMs;
  @HiveField(3)
  final List<PurchaseItemModel> itemModels;
  @override
  @HiveField(4)
  final String note;
  @override
  @HiveField(5, defaultValue: '')
  final String supplierId;

  PurchaseModel({
    required this.id,
    this.supplier = '',
    this.supplierId = '',
    required this.createdAtMs,
    required this.itemModels,
    this.note = '',
  }) : super(
          id: id,
          supplier: supplier,
          supplierId: supplierId,
          createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
          items: itemModels,
          note: note,
        );

  factory PurchaseModel.fromEntity(Purchase p) => PurchaseModel(
        id: p.id,
        supplier: p.supplier,
        supplierId: p.supplierId,
        createdAtMs: p.createdAt.millisecondsSinceEpoch,
        itemModels: p.items.map(PurchaseItemModel.fromEntity).toList(),
        note: p.note,
      );
}
