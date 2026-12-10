import 'package:hive/hive.dart';

import '../../domain/entities/stock_movement.dart';

part 'stock_movement_model.g.dart';

@HiveType(typeId: 10)
class StockMovementModel extends StockMovement {
  @override
  @HiveField(0)
  final String id;
  @override
  @HiveField(1)
  final String productId;
  @override
  @HiveField(2)
  final String productName;
  @HiveField(3)
  final String typeRaw;
  @override
  @HiveField(4)
  final int delta;
  @override
  @HiveField(5)
  final int previousStock;
  @override
  @HiveField(6)
  final int resultingStock;
  @override
  @HiveField(7)
  final String referenceId;
  @HiveField(8)
  final int createdAtMs;
  @override
  @HiveField(9, defaultValue: '')
  final String reason;
  @override
  @HiveField(10, defaultValue: 0.0)
  final double unitCost;

  StockMovementModel({
    required this.id,
    required this.productId,
    required this.productName,
    required this.typeRaw,
    required this.delta,
    required this.previousStock,
    required this.resultingStock,
    required this.referenceId,
    required this.createdAtMs,
    this.reason = '',
    this.unitCost = 0,
  }) : super(
          id: id,
          productId: productId,
          productName: productName,
          type: StockMovementType.values.firstWhere((t) => t.name == typeRaw,
              orElse: () => StockMovementType.adjustment),
          delta: delta,
          previousStock: previousStock,
          resultingStock: resultingStock,
          referenceId: referenceId,
          createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
          reason: reason,
          unitCost: unitCost,
        );

  factory StockMovementModel.fromEntity(StockMovement m) => StockMovementModel(
        id: m.id,
        productId: m.productId,
        productName: m.productName,
        typeRaw: m.type.name,
        delta: m.delta,
        previousStock: m.previousStock,
        resultingStock: m.resultingStock,
        referenceId: m.referenceId,
        createdAtMs: m.createdAt.millisecondsSinceEpoch,
        reason: m.reason,
        unitCost: m.unitCost,
      );
}
