import 'package:hive/hive.dart';

import '../../domain/entities/supplier.dart';

part 'supplier_model.g.dart';

@HiveType(typeId: 11)
class SupplierModel extends Supplier {
  @override
  @HiveField(0)
  final String id;
  @override
  @HiveField(1)
  final String name;
  @override
  @HiveField(2, defaultValue: '')
  final String phone;
  @override
  @HiveField(3, defaultValue: '')
  final String address;
  @override
  @HiveField(4, defaultValue: '')
  final String note;
  @override
  @HiveField(5, defaultValue: true)
  final bool active;
  @HiveField(6)
  final int createdAtMs;

  SupplierModel({
    required this.id,
    required this.name,
    this.phone = '',
    this.address = '',
    this.note = '',
    this.active = true,
    required this.createdAtMs,
  }) : super(
          id: id,
          name: name,
          phone: phone,
          address: address,
          note: note,
          active: active,
          createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
        );

  factory SupplierModel.fromEntity(Supplier s) => SupplierModel(
        id: s.id,
        name: s.name,
        phone: s.phone,
        address: s.address,
        note: s.note,
        active: s.active,
        createdAtMs: s.createdAt.millisecondsSinceEpoch,
      );
}
