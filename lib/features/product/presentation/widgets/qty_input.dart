import 'package:flutter/services.dart';

import '../../domain/entities/product.dart';

/// Keyboard and filter for a quantity field of [p]: kg with a decimal
/// comma for weight products, whole numbers otherwise.
TextInputType qtyKeyboard(Product p) => p.soldByWeight
    ? const TextInputType.numberWithOptions(decimal: true)
    : TextInputType.number;

List<TextInputFormatter> qtyFormatters(Product p) => [
      p.soldByWeight
          ? FilteringTextInputFormatter.allow(RegExp(r'[0-9.,/]'))
          : FilteringTextInputFormatter.digitsOnly
    ];
