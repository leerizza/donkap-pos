import 'package:equatable/equatable.dart';

class Supplier extends Equatable {
  final String id;
  final String name;
  final String phone;
  final String address;
  final String note;
  final bool active;
  final DateTime createdAt;

  const Supplier({
    required this.id,
    required this.name,
    this.phone = '',
    this.address = '',
    this.note = '',
    this.active = true,
    required this.createdAt,
  });

  /// Names are matched without case and surrounding spaces, so "cv maju "
  /// and "CV Maju" are one supplier.
  static String normalize(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  Supplier copyWith(
          {String? name,
          String? phone,
          String? address,
          String? note,
          bool? active}) =>
      Supplier(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        address: address ?? this.address,
        note: note ?? this.note,
        active: active ?? this.active,
        createdAt: createdAt,
      );

  @override
  List<Object?> get props =>
      [id, name, phone, address, note, active, createdAt];
}
