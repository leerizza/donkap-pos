import '../../product/domain/entities/product.dart';
import '../../transaction/domain/entities/transaction.dart';

/// One product's line in the restock advice.
class RestockLine {
  final Product product;

  /// Pcs sold in the last [RestockAdvice.windowDays] days.
  final int sold;
  final double perDay;

  /// Days the current stock lasts at [perDay]; null when nothing sold.
  final double? daysLeft;

  /// Pcs to buy to reach [RestockAdvice.targetDays] of stock, rounded up to
  /// whole packs when the product has one. 0 = no advice.
  final int suggested;

  const RestockLine({
    required this.product,
    required this.sold,
    required this.perDay,
    required this.daysLeft,
    required this.suggested,
  });
}

/// Restock advice from local sales only — plain arithmetic, no prediction
/// service. Rules (also shown to the user, see docs/INVENTORY.md):
/// - average sold per day over the last 30 days (cancelled sales excluded);
/// - "perlu dibeli": tracked products that are sold out, at or below the
///   low-stock limit, or that last fewer than [warnDays] days;
/// - suggested quantity = enough for [targetDays] days minus current stock;
///   products with no sales in 30 days get no suggested quantity;
/// - "jarang terjual": tracked products with stock but no sale in 30 days.
class RestockAdvice {
  static const windowDays = 30;
  static const warnDays = 7;
  static const targetDays = 21;

  final List<RestockLine> toBuy;
  final List<RestockLine> bestSellers;
  final List<RestockLine> slowMovers;

  const RestockAdvice(this.toBuy, this.bestSellers, this.slowMovers);

  factory RestockAdvice.compute(
      List<Product> products, List<Transaction> transactions, DateTime now) {
    final since = now.subtract(const Duration(days: windowDays));
    final sold = <String, int>{};
    for (final t in transactions) {
      if (t.isVoided ||
          t.createdAt.isBefore(since) ||
          t.createdAt.isAfter(now)) {
        continue;
      }
      for (final i in t.items) {
        sold.update(i.productId, (q) => q + i.quantity,
            ifAbsent: () => i.quantity);
      }
    }

    RestockLine line(Product p) {
      final n = sold[p.id] ?? 0;
      final perDay = n / windowDays;
      final daysLeft = perDay > 0 ? p.stock / perDay : null;
      var suggested = 0;
      if (p.trackStock && perDay > 0) {
        suggested = (perDay * targetDays - p.stock).ceil();
        if (suggested < 0) suggested = 0;
        if (suggested > 0 && p.hasPack) {
          suggested = (suggested / p.packSize).ceil() * p.packSize;
        }
        if (suggested > 0 && p.soldByWeight) {
          suggested =
              (suggested / Product.gramsPerKg).ceil() * Product.gramsPerKg;
        }
      }
      return RestockLine(
          product: p,
          sold: n,
          perDay: perDay,
          daysLeft: daysLeft,
          suggested: suggested);
    }

    final lines = products.map(line).toList();
    final toBuy = lines.where((l) {
      final p = l.product;
      if (!p.trackStock) return false;
      return p.stock <= 0 ||
          p.isLowStock ||
          (l.daysLeft != null && l.daysLeft! < warnDays);
    }).toList()
      ..sort((a, b) {
        final sa = a.daysLeft ?? double.infinity;
        final sb = b.daysLeft ?? double.infinity;
        final c = a.product.stock / a.product.priceBasis -
            b.product.stock / b.product.priceBasis;
        return sa != sb ? sa.compareTo(sb) : c.sign.toInt();
      });
    // Kilos and pieces compared as numbers: 3 kg ranks like 3 pcs.
    double soldScaled(RestockLine l) => l.sold / l.product.priceBasis;
    double stock(RestockLine l) => l.product.stock / l.product.priceBasis;
    final best = lines.where((l) => l.sold > 0).toList()
      ..sort((a, b) => soldScaled(b).compareTo(soldScaled(a)));
    final slow = lines
        .where(
            (l) => l.product.trackStock && l.product.stock > 0 && l.sold == 0)
        .toList()
      ..sort((a, b) => stock(b).compareTo(stock(a)));
    return RestockAdvice(toBuy, best.take(10).toList(), slow);
  }
}
