/// Weighted-average harga modal after receiving goods. See docs/INVENTORY.md.
class AverageCost {
  /// [quantity] and [unitCost] cover only purchase lines with a price; lines
  /// without one add stock but leave the cost as it was.
  /// When the old cost is unknown (0) or there was no stock, the purchase
  /// price becomes the cost. Rounded to whole rupiah.
  static double after({
    required int stockBefore,
    required double costBefore,
    required int quantity,
    required double unitCost,
  }) {
    if (quantity <= 0 || unitCost <= 0) return costBefore;
    if (stockBefore <= 0 || costBefore <= 0) return unitCost.roundToDouble();
    final total = stockBefore * costBefore + quantity * unitCost;
    return (total / (stockBefore + quantity)).roundToDouble();
  }
}
