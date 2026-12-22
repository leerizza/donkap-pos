import 'entities/product.dart';

/// Decides when the low-stock banner shows. Closing it hides only the products
/// that are low right now: it returns once another product runs low, or once a
/// restocked product runs low again.
class LowStockAlert {
  Set<String> _dismissed = {};

  /// Number of low-stock products to announce, 0 when there is nothing new.
  int count(List<Product> products) {
    final low = _lowIds(products);
    _dismissed = _dismissed.intersection(low);
    return low.length > _dismissed.length ? low.length : 0;
  }

  void dismiss(List<Product> products) => _dismissed = _lowIds(products);

  static Set<String> _lowIds(List<Product> products) => {
        for (final p in products)
          if (p.isLowStock) p.id
      };
}
