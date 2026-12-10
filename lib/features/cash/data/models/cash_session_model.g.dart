// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cash_session_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class CashEntryModelAdapter extends TypeAdapter<CashEntryModel> {
  @override
  final int typeId = 13;

  @override
  CashEntryModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CashEntryModel(
      id: fields[0] as String,
      isIn: fields[1] as bool,
      amount: fields[2] as double,
      note: fields[3] == null ? '' : fields[3] as String,
      atMs: fields[4] as int,
    );
  }

  @override
  void write(BinaryWriter writer, CashEntryModel obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.isIn)
      ..writeByte(2)
      ..write(obj.amount)
      ..writeByte(3)
      ..write(obj.note)
      ..writeByte(4)
      ..write(obj.atMs);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CashEntryModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class CashSessionModelAdapter extends TypeAdapter<CashSessionModel> {
  @override
  final int typeId = 12;

  @override
  CashSessionModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CashSessionModel(
      id: fields[0] as String,
      openedAtMs: fields[1] as int,
      openingBalance: fields[2] as double,
      entryModels: (fields[3] as List).cast<CashEntryModel>(),
      closedAtMs: fields[4] as int?,
      countedCash: fields[5] as double?,
      closingNote: fields[6] == null ? '' : fields[6] as String,
      summaryRaw: (fields[7] as Map?)?.cast<dynamic, dynamic>(),
    );
  }

  @override
  void write(BinaryWriter writer, CashSessionModel obj) {
    writer
      ..writeByte(8)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.openedAtMs)
      ..writeByte(2)
      ..write(obj.openingBalance)
      ..writeByte(3)
      ..write(obj.entryModels)
      ..writeByte(4)
      ..write(obj.closedAtMs)
      ..writeByte(5)
      ..write(obj.countedCash)
      ..writeByte(6)
      ..write(obj.closingNote)
      ..writeByte(7)
      ..write(obj.summaryRaw);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CashSessionModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
