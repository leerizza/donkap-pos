// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'stock_movement_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class StockMovementModelAdapter extends TypeAdapter<StockMovementModel> {
  @override
  final int typeId = 10;

  @override
  StockMovementModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return StockMovementModel(
      id: fields[0] as String,
      productId: fields[1] as String,
      productName: fields[2] as String,
      typeRaw: fields[3] as String,
      delta: fields[4] as int,
      previousStock: fields[5] as int,
      resultingStock: fields[6] as int,
      referenceId: fields[7] as String,
      createdAtMs: fields[8] as int,
      reason: fields[9] == null ? '' : fields[9] as String,
      unitCost: fields[10] == null ? 0.0 : fields[10] as double,
    );
  }

  @override
  void write(BinaryWriter writer, StockMovementModel obj) {
    writer
      ..writeByte(11)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.productId)
      ..writeByte(2)
      ..write(obj.productName)
      ..writeByte(3)
      ..write(obj.typeRaw)
      ..writeByte(4)
      ..write(obj.delta)
      ..writeByte(5)
      ..write(obj.previousStock)
      ..writeByte(6)
      ..write(obj.resultingStock)
      ..writeByte(7)
      ..write(obj.referenceId)
      ..writeByte(8)
      ..write(obj.createdAtMs)
      ..writeByte(9)
      ..write(obj.reason)
      ..writeByte(10)
      ..write(obj.unitCost);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StockMovementModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
