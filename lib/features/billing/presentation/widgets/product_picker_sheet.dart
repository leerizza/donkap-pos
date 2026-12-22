import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../bloc/billing_bloc.dart';
import 'cart_actions.dart';

/// Search & tap-to-add list for items without a barcode. Stays open so the
/// cashier can add several products in a row.
class ProductPickerSheet extends StatefulWidget {
  const ProductPickerSheet({super.key});

  @override
  State<ProductPickerSheet> createState() => _ProductPickerSheetState();
}

class _ProductPickerSheetState extends State<ProductPickerSheet> {
  final _search = TextEditingController();
  String _query = '';
  String? _category;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Enter on the field: an exact barcode goes straight into the cart, so a
  /// damaged label can be typed in by hand.
  void _submit(List<Product> products) {
    final code = _query.trim();
    if (code.isEmpty) return;
    final match = products.where((p) => p.barcode == code).firstOrNull ??
        products.where((p) => p.quantityForBarcode(code) != null).firstOrNull;
    if (match == null) return;
    addProductToCart(context, match,
        quantity: match.quantityForBarcode(code) ?? 1);
    _search.clear();
    setState(() => _query = '');
  }

  static bool _looksLikeBarcode(String q) => RegExp(r'^\d{4,}$').hasMatch(q);

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductBloc>().state.products;
    final cart = context.watch<BillingBloc>().state.cartItems;
    final qtyById = {for (final c in cart) c.product.id: c.quantity};

    final categories = products
        .map((p) => p.category)
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final q = _query.toLowerCase();
    final filtered = products.where((p) {
      if (_category != null && p.category != _category) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) || p.barcode.contains(q);
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Tambah ke keranjang',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800)),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 18)),
                    child: const Text('Selesai'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _search,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (_) => _submit(products),
                decoration: const InputDecoration(
                  hintText: 'Nama produk atau nomor barcode',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            if (categories.isNotEmpty)
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: [
                    _chip('Semua', _category == null,
                        () => setState(() => _category = null)),
                    for (final c in categories)
                      _chip(c, _category == c,
                          () => setState(() => _category = c)),
                  ],
                ),
              ),
            const Divider(),
            Expanded(
              child: filtered.isEmpty
                  ? EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'Produk tidak ditemukan',
                      message: _looksLikeBarcode(_query.trim())
                          ? 'Barcode ${_query.trim()} belum terdaftar.'
                          : 'Coba kata kunci lain.',
                      action: _looksLikeBarcode(_query.trim())
                          ? OutlinedButton(
                              onPressed: () =>
                                  Navigator.pop(context, _query.trim()),
                              child: const Text('Daftarkan produk baru'),
                            )
                          : null,
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) =>
                          const Divider(indent: 16, endIndent: 16),
                      itemBuilder: (_, i) =>
                          _tile(filtered[i], qtyById[filtered[i].id] ?? 0),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _tile(Product p, int inCart) {
    final outOfStock = p.isOutOfStock;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () => addProductToCart(context, p),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Row(children: [
                    Text(
                        p.soldByWeight
                            ? '${AppFormatters.rupiah(p.price)}/kg'
                            : AppFormatters.rupiah(p.price),
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark)),
                    const SizedBox(width: 8),
                    Text(
                        !p.trackStock
                            ? 'Stok tidak dihitung'
                            : outOfStock
                                ? 'Stok habis'
                                : 'Stok ${p.qtyText(p.stock)}',
                        style: TextStyle(
                            fontSize: 12,
                            color: outOfStock
                                ? AppColors.danger
                                : AppColors.muted)),
                  ]),
                ],
              ),
            ),
            if (p.units.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: OutlinedButton(
                  onPressed: () => context.read<BillingBloc>().add(
                      AddProductToCartEvent(p, quantity: p.units.first.size)),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700),
                  ),
                  child: Text('+1 ${p.units.first.name}'),
                ),
              ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: inCart > 0
                  ? Container(
                      key: const ValueKey('qty'),
                      constraints: const BoxConstraints(minWidth: 36),
                      height: 36,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(p.qtyText(inCart),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800)),
                    )
                  : Container(
                      key: const ValueKey('add'),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: const Icon(Icons.add_rounded,
                          color: AppColors.primaryDark),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
