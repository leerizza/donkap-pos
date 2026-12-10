import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/supplier_repository.dart';
import '../../domain/entities/supplier.dart';

sealed class SupplierEvent {}

class LoadSuppliers extends SupplierEvent {}

class SaveSupplier extends SupplierEvent {
  final Supplier supplier;
  SaveSupplier(this.supplier);
}

class SupplierState extends Equatable {
  final List<Supplier> suppliers;
  final String? error;

  /// Id of the supplier just saved; screens close their form on it.
  final String? savedId;

  const SupplierState({this.suppliers = const [], this.error, this.savedId});

  List<Supplier> get active => suppliers.where((s) => s.active).toList();

  Supplier? byId(String id) => suppliers.where((s) => s.id == id).firstOrNull;

  @override
  List<Object?> get props => [suppliers, error, savedId];
}

class SupplierBloc extends Bloc<SupplierEvent, SupplierState> {
  final SupplierRepository repository;

  SupplierBloc(this.repository) : super(const SupplierState()) {
    on<LoadSuppliers>(
        (e, emit) => emit(SupplierState(suppliers: repository.getAll())));
    on<SaveSupplier>((e, emit) async {
      final r = await repository.save(e.supplier);
      r.fold(
        (f) =>
            emit(SupplierState(suppliers: state.suppliers, error: f.message)),
        (s) =>
            emit(SupplierState(suppliers: repository.getAll(), savedId: s.id)),
      );
    });
  }
}
