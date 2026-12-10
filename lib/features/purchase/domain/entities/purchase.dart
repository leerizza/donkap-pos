import 'package:equatable/equatable.dart';

class PurchaseItem extends Equatable {
  final String productId;
  final String productName;
  final int quantity;

  /// Harga beli per unit.
  final double unitCost;

  const PurchaseItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitCost,
  });

  double get total => unitCost * quantity;

  PurchaseItem copyWith({int? quantity, double? unitCost}) => PurchaseItem(
        productId: productId,
        productName: productName,
        quantity: quantity ?? this.quantity,
        unitCost: unitCost ?? this.unitCost,
      );

  @override
  List<Object?> get props => [productId, productName, quantity, unitCost];
}

/// Stock bought from a supplier (barang masuk).
class Purchase extends Equatable {
  final String id;
  /// Supplier name as typed (kept for purchases made before the supplier
  /// list existed).
  final String supplier;

  /// Supplier record; empty when no supplier was given.
  final String supplierId;
  final DateTime createdAt;
  final List<PurchaseItem> items;
  final String note;

  const Purchase({
    required this.id,
    this.supplier = '',
    this.supplierId = '',
    required this.createdAt,
    required this.items,
    this.note = '',
  });

  double get total => items.fold(0.0, (s, i) => s + i.total);
  int get itemCount => items.fold(0, (s, i) => s + i.quantity);

  Purchase withSupplier(String id, String name) => Purchase(
        id: this.id,
        supplier: name,
        supplierId: id,
        createdAt: createdAt,
        items: items,
        note: note,
      );

  @override
  List<Object?> get props =>
      [id, supplier, supplierId, createdAt, items, note];
}
