// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'product_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ProductModelAdapter extends TypeAdapter<ProductModel> {
  @override
  final int typeId = 0;

  @override
  ProductModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ProductModel(
      id: fields[0] as String,
      name: fields[1] as String,
      barcode: fields[2] as String,
      price: fields[3] as double,
      stock: fields[4] as int,
      category: fields[5] as String,
      costPrice: fields[6] == null ? 0.0 : fields[6] as double,
      wholesaleMinQty: fields[7] == null ? 0 : fields[7] as int,
      wholesalePrice: fields[8] == null ? 0.0 : fields[8] as double,
      packName: fields[9] == null ? '' : fields[9] as String,
      packSize: fields[10] == null ? 0 : fields[10] as int,
      trackStockRaw: fields[11] as bool?,
      unit: fields[12] == null ? '' : fields[12] as String,
      unitsRaw: (fields[13] as List?)?.cast<dynamic>(),
      soldByWeight: fields[14] == null ? false : fields[14] as bool,
      quickButton: fields[15] == null ? false : fields[15] as bool,
    );
  }

  @override
  void write(BinaryWriter writer, ProductModel obj) {
    writer
      ..writeByte(16)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.barcode)
      ..writeByte(3)
      ..write(obj.price)
      ..writeByte(4)
      ..write(obj.stock)
      ..writeByte(5)
      ..write(obj.category)
      ..writeByte(6)
      ..write(obj.costPrice)
      ..writeByte(7)
      ..write(obj.wholesaleMinQty)
      ..writeByte(8)
      ..write(obj.wholesalePrice)
      ..writeByte(9)
      ..write(obj.packName)
      ..writeByte(10)
      ..write(obj.packSize)
      ..writeByte(11)
      ..write(obj.trackStockRaw)
      ..writeByte(12)
      ..write(obj.unit)
      ..writeByte(13)
      ..write(obj.unitsRaw)
      ..writeByte(14)
      ..write(obj.soldByWeight)
      ..writeByte(15)
      ..write(obj.quickButton);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProductModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
