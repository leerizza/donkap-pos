import 'package:equatable/equatable.dart';

import '../../../../core/utils/app_formatters.dart';

class PurchaseItem extends Equatable {
  final String productId;
  final String productName;
  final int quantity;

  /// Harga beli per unit.
  final double unitCost;

  /// 1000 for a weight product: [quantity] in grams, [unitCost] per kg.
  final int priceBasis;

  const PurchaseItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitCost,
    this.priceBasis = 1,
  });

  bool get byWeight => priceBasis > 1;

  double get total => unitCost * quantity / priceBasis;

  int get pieces => byWeight ? 1 : quantity;

  String get qtyText => byWeight ? AppFormatters.kg(quantity) : '$quantity';

  PurchaseItem copyWith({int? quantity, double? unitCost}) => PurchaseItem(
        productId: productId,
        productName: productName,
        quantity: quantity ?? this.quantity,
        unitCost: unitCost ?? this.unitCost,
        priceBasis: priceBasis,
      );

  @override
  List<Object?> get props =>
      [productId, productName, quantity, unitCost, priceBasis];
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
  int get itemCount => items.fold(0, (s, i) => s + i.pieces);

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
