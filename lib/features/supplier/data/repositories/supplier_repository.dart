import 'package:fpdart/fpdart.dart';

import '../../../../core/data/hive_database.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/supplier.dart';
import '../models/supplier_model.dart';

class SupplierRepository {
  List<Supplier> getAll() => HiveDatabase.supplierBox.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// One box, one record: no journal needed.
  Future<Either<Failure, Supplier>> save(Supplier s) async {
    final name = s.name.trim();
    if (name.isEmpty) {
      return const Left(ValidationFailure('Nama supplier wajib diisi.'));
    }
    final key = Supplier.normalize(name);
    final clash = HiveDatabase.supplierBox.values
        .where((o) => o.id != s.id && Supplier.normalize(o.name) == key)
        .firstOrNull;
    if (clash != null) {
      return Left(ValidationFailure('Supplier "${clash.name}" sudah ada.'));
    }
    try {
      final model = SupplierModel.fromEntity(s.copyWith(
          name: name,
          phone: s.phone.trim(),
          address: s.address.trim(),
          note: s.note.trim()));
      await HiveDatabase.supplierBox.put(model.id, model);
      return Right(model);
    } catch (e) {
      return Left(CacheFailure('Supplier gagal disimpan: $e'));
    }
  }
}
