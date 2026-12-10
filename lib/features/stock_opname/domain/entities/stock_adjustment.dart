import 'package:equatable/equatable.dart';

// Stored by name: append new values, never rename.
enum StockAdjustmentReason {
  damaged,
  lost,
  correction,
  other,
  expired,
  returnToSupplier,
  restock,
}

/// A stock change asked for by the user (stock opname, "Tambah stok").
/// The repository reads the persisted stock itself, so a stale screen
/// cannot overwrite a newer value.
class StockChangeRequest extends Equatable {
  /// Stable per submission; a retry with the same id is ignored.
  final String operationId;
  final String productId;

  /// true: [quantity] is the counted stock. false: [quantity] is added.
  final bool setCount;
  final int quantity;
  final StockAdjustmentReason reason;
  final String note;
  final DateTime at;

  const StockChangeRequest({
    required this.operationId,
    required this.productId,
    required this.setCount,
    required this.quantity,
    required this.reason,
    this.note = '',
    required this.at,
  });

  @override
  List<Object?> get props =>
      [operationId, productId, setCount, quantity, reason, note, at];
}

class StockAdjustment extends Equatable {
  final String id;
  final String productId;
  final String productName;
  final int previousStock;
  final int newStock;
  final StockAdjustmentReason reason;
  final String note;
  final DateTime createdAt;

  int get delta => newStock - previousStock;

  const StockAdjustment({
    required this.id,
    required this.productId,
    required this.productName,
    required this.previousStock,
    required this.newStock,
    required this.reason,
    this.note = '',
    required this.createdAt,
  });

  @override
  List<Object?> get props => [
        id,
        productId,
        productName,
        previousStock,
        newStock,
        reason,
        note,
        createdAt,
      ];
}
