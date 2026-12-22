import 'entities/product.dart';

/// Stock rules shared by the cart and checkout.
class StockRules {
  StockRules._();

  /// Null when [quantity] units of [product] may be sold, otherwise the
  /// message to show. Untracked products never block a sale.
  static String? sellProblem(Product product, int quantity) {
    if (!product.trackStock || quantity <= product.stock) return null;
    if (product.stock <= 0) return '${product.name} sudah habis.';
    final left = product.soldByWeight
        ? product.qtyText(product.stock)
        : '${product.stock} barang';
    return 'Stok ${product.name} tidak cukup. Sisa $left.';
  }
}
