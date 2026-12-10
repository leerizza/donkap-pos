import 'package:equatable/equatable.dart';

enum StockMovementType {
  opening,
  sale,
  saleReversal,
  purchase,
  purchaseReturn,
  adjustment,
  damaged,
  expired;

  String get label => switch (this) {
        opening => 'Saldo awal',
        sale => 'Penjualan',
        saleReversal => 'Batal jual',
        purchase => 'Barang masuk',
        purchaseReturn => 'Retur ke supplier',
        adjustment => 'Penyesuaian',
        damaged => 'Rusak',
        expired => 'Kedaluwarsa',
      };
}

/// One change of a tracked product's stock, in pcs (base unit).
///
/// Written in the same journal record as the stock itself, so the ledger
/// and Product.stock never disagree. [id] is `<referenceId>:<productId>`:
/// re-applying an operation overwrites the same entry instead of adding one.
class StockMovement extends Equatable {
  final String id;
  final String productId;
  final String productName;
  final StockMovementType type;
  final int delta;
  final int previousStock;
  final int resultingStock;

  /// Id of the sale, void, purchase or adjustment that caused it.
  final String referenceId;
  final DateTime createdAt;
  final String reason;

  /// Cost per pcs at the time (purchases: purchase price; others: harga
  /// modal then). 0 when unknown.
  final double unitCost;

  const StockMovement({
    required this.id,
    required this.productId,
    required this.productName,
    required this.type,
    required this.delta,
    required this.previousStock,
    required this.resultingStock,
    required this.referenceId,
    required this.createdAt,
    this.reason = '',
    this.unitCost = 0,
  });

  static String idFor(String referenceId, String productId) =>
      '$referenceId:$productId';

  @override
  List<Object?> get props => [
        id,
        productId,
        productName,
        type,
        delta,
        previousStock,
        resultingStock,
        referenceId,
        createdAt,
        reason,
        unitCost,
      ];
}
