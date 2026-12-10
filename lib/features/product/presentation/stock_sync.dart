import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'bloc/product_bloc.dart';

/// Adds [deltaByProductId] to current stock (negative to sell), never below 0.
void applyStockDelta(BuildContext context, Map<String, int> deltaByProductId) {
  final bloc = context.read<ProductBloc>();
  for (final product in bloc.state.products) {
    final delta = deltaByProductId[product.id];
    if (delta == null || delta == 0) continue;
    final newStock = (product.stock + delta).clamp(0, 1 << 31);
    bloc.add(UpdateProduct(product.copyWith(stock: newStock), silent: true));
  }
}
