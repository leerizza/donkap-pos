import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../product/domain/entities/product.dart';
import '../bloc/billing_bloc.dart';
import 'weight_sheet.dart';

/// Puts [p] in the cart: [quantity] units, or for a weight product the
/// weight chosen in the weight sheet (nothing when it is cancelled).
Future<void> addProductToCart(BuildContext context, Product p,
    {int quantity = 1, bool fromScan = false}) async {
  final bloc = context.read<BillingBloc>();
  if (!p.soldByWeight) {
    bloc.add(AddProductToCartEvent(p, quantity: quantity, fromScan: fromScan));
    return;
  }
  final grams = await showWeightSheet(context, p);
  if (grams != null) {
    bloc.add(AddProductToCartEvent(p, quantity: grams, fromScan: fromScan));
  }
}
