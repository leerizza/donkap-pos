import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../../domain/entities/purchase.dart';
import '../../../supplier/presentation/bloc/supplier_bloc.dart';
import '../bloc/purchase_bloc.dart';

class _Line {
  final Product product;
  final TextEditingController qty;
  final TextEditingController cost;

  /// [quantity] in base units; defaults to 1 pcs or 1 kg.
  _Line(this.product, {int? quantity})
      : qty = TextEditingController(
            text: _qtyText(product, quantity ?? product.priceBasis)),
        cost = TextEditingController(
            text: product.costPrice > 0
                ? AppFormatters.number(product.costPrice)
                : '');

  static String _qtyText(Product p, int q) =>
      p.soldByWeight ? AppFormatters.kgNumber(q) : '$q';

  /// Base units: grams for a weight product (typed in kg).
  int get quantity => product.soldByWeight
      ? AppFormatters.parseKg(qty.text) ?? 0
      : int.tryParse(qty.text) ?? 0;
  double get unitCost => AppFormatters.parseMoney(cost.text);
  double get total => unitCost * quantity / product.priceBasis;

  void add(int baseUnits) => qty.text = _qtyText(product, quantity + baseUnits);

  void dispose() {
    qty.dispose();
    cost.dispose();
  }
}

/// Records stock bought from a supplier: raises stock and updates harga modal.
class PurchaseFormPage extends StatefulWidget {
  const PurchaseFormPage({super.key});

  @override
  State<PurchaseFormPage> createState() => _PurchaseFormPageState();
}

class _PurchaseFormPageState extends State<PurchaseFormPage> {
  final _supplier = TextEditingController();
  final _note = TextEditingController();
  final List<_Line> _lines = [];

  /// Stable for this form: re-submitting after a failure cannot record the
  /// purchase twice.
  final String _purchaseId = const Uuid().v4();

  @override
  void dispose() {
    _supplier.dispose();
    _note.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  double get _total => _lines.fold(0.0, (s, l) => s + l.total);

  void _addProduct(Product p, {int? quantity}) {
    final existing = _lines.where((l) => l.product.id == p.id).firstOrNull;
    setState(() {
      if (existing != null) {
        existing.add(quantity ?? p.priceBasis);
      } else {
        _lines.add(_Line(p, quantity: quantity));
      }
    });
  }

  Future<void> _pickProduct() async {
    final product = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _ProductChooser(),
    );
    if (product != null) _addProduct(product);
  }

  Future<void> _scan() async {
    final code = await context.push<String>('/scanner');
    if (code == null || !mounted) return;
    final products = context.read<ProductBloc>().state.products;
    final p = products.where((p) => p.barcode == code).firstOrNull ??
        products.where((p) => p.quantityForBarcode(code) != null).firstOrNull;
    if (p == null) {
      showAppSnack(context, 'Barcode $code belum terdaftar di produk',
          tone: Tone.warning);
    } else {
      _addProduct(p,
          quantity: p.soldByWeight ? null : p.quantityForBarcode(code));
    }
  }

  String? get _blockReason {
    if (_lines.isEmpty) return 'Tambahkan barang dulu';
    if (_lines.any((l) => l.quantity <= 0)) return 'Jumlah barang harus > 0';
    return null;
  }

  void _save() {
    context.read<PurchaseBloc>().add(SavePurchase(Purchase(
          id: _purchaseId,
          supplier: _supplier.text.trim(),
          createdAt: DateTime.now(),
          note: _note.text.trim(),
          items: [
            for (final l in _lines)
              PurchaseItem(
                productId: l.product.id,
                productName: l.product.name,
                quantity: l.quantity,
                unitCost: l.unitCost,
                priceBasis: l.product.priceBasis,
              ),
          ],
        )));
  }

  void _onPurchaseState(BuildContext context, PurchaseState state) {
    if (state.error != null) {
      showAppSnack(context, state.error!, tone: Tone.danger);
    } else if (state.savedId == _purchaseId) {
      context.read<ProductBloc>().add(LoadProducts());
      context.read<SupplierBloc>().add(LoadSuppliers());
      final units = _lines.fold(
          0, (s, l) => s + (l.product.soldByWeight ? 1 : l.quantity));
      showAppSnack(context, 'Stok $units barang ditambahkan',
          tone: Tone.success);
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final suppliers = [
      for (final s in context.read<SupplierBloc>().state.active) s.name
    ];
    final block = _blockReason;

    final saving = context.watch<PurchaseBloc>().state.submitting;
    return BlocListener<PurchaseBloc, PurchaseState>(
      listener: _onPurchaseState,
      child: Scaffold(
        appBar: AppBar(title: const Text('Barang Masuk')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('Supplier', hint: 'opsional'),
                  Autocomplete<String>(
                    optionsBuilder: (v) {
                      final q = v.text.trim().toLowerCase();
                      return q.isEmpty
                          ? suppliers
                          : suppliers.where((s) => s.toLowerCase().contains(q));
                    },
                    onSelected: (s) => _supplier.text = s,
                    fieldViewBuilder: (context, ctrl, focus, _) => TextField(
                      controller: ctrl,
                      focusNode: focus,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        hintText: 'Pilih atau ketik nama baru',
                        helperText: 'Nama baru otomatis masuk daftar supplier',
                        prefixIcon: Icon(Icons.local_shipping_rounded),
                      ),
                      onChanged: (v) => _supplier.text = v,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionTitle('Barang (${_lines.length})',
                subtitle: 'Harga modal jadi rata-rata stok lama dan baru'),
            if (_lines.isEmpty)
              const AppCard(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                      'Belum ada barang. Tambah lewat tombol di bawah atau scan barcode.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted)),
                ),
              )
            else
              for (final l in _lines) ...[
                _lineCard(l),
                const SizedBox(height: 10),
              ],
            const SizedBox(height: 4),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickProduct,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Tambah barang'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: _scan,
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(56, 52), padding: EdgeInsets.zero),
                child: const Icon(Icons.qr_code_scanner_rounded,
                    color: AppColors.primary),
              ),
            ]),
            const SizedBox(height: 16),
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                hintText: 'cth. nota no. 123',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomActionBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                const Text('Total belanja',
                    style: TextStyle(
                        fontWeight: FontWeight.w600, color: AppColors.muted)),
                const Spacer(),
                Text(AppFormatters.rupiah(_total),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: block == null && !saving ? _save : null,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                      saving ? 'Menyimpan…' : block ?? 'Simpan & Tambah Stok'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lineCard(_Line l) {
    final p = l.product;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                  Text(
                      p.trackStock
                          ? 'Stok ${p.qtyText(p.stock)} → ${p.qtyText(p.stock + l.quantity)}'
                          : 'Stok mulai dihitung: ${p.qtyText(l.quantity)}',
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.success)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Hapus',
              onPressed: () => setState(() {
                _lines.remove(l);
                l.dispose();
              }),
              icon: const Icon(Icons.close_rounded, color: AppColors.muted),
            ),
          ]),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: l.qty,
                    keyboardType: p.soldByWeight
                        ? const TextInputType.numberWithOptions(decimal: true)
                        : TextInputType.number,
                    inputFormatters: [
                      p.soldByWeight
                          ? FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,/]'))
                          : FilteringTextInputFormatter.digitsOnly
                    ],
                    decoration: InputDecoration(
                        labelText: 'Jumlah', suffixText: p.unitLabel),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: l.cost,
                    keyboardType: TextInputType.number,
                    inputFormatters: [ThousandsInputFormatter()],
                    decoration: InputDecoration(
                        labelText: 'Harga beli/${p.unitLabel}',
                        prefixText: 'Rp '),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ),
          if (p.units.isNotEmpty || l.total > 0) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(children: [
                Expanded(
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final u in p.units)
                      ActionChip(
                        label: Text('+1 ${u.name} (${u.size})'),
                        onPressed: () => setState(() => l.add(u.size)),
                      ),
                  ]),
                ),
                if (l.total > 0)
                  Text(AppFormatters.rupiah(l.total),
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, color: AppColors.ink)),
              ]),
            ),
          ],
          if (p.hasCost && l.unitCost > 0 && l.unitCost != p.costPrice)
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 8),
              child: Text(
                  'Modal berubah: ${AppFormatters.rupiah(p.costPrice)} → ${AppFormatters.rupiah(l.unitCost)}',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: l.unitCost > p.costPrice
                          ? AppColors.danger
                          : AppColors.success)),
            ),
        ],
      ),
    );
  }
}

class _ProductChooser extends StatefulWidget {
  const _ProductChooser();

  @override
  State<_ProductChooser> createState() => _ProductChooserState();
}

class _ProductChooserState extends State<_ProductChooser> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final products = context
        .watch<ProductBloc>()
        .state
        .products
        .where((p) => p.name.toLowerCase().contains(_q.toLowerCase()))
        .toList()
      ..sort((a, b) => a.stock.compareTo(b.stock));
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Pilih barang',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(
                hintText: 'Cari produk',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.separated(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
              itemCount: products.length,
              separatorBuilder: (_, __) =>
                  const Divider(indent: 16, endIndent: 16),
              itemBuilder: (_, i) {
                final p = products[i];
                return ListTile(
                  title: Text(p.name),
                  subtitle: Text(
                      'Stok ${p.stock}${p.hasCost ? ' · modal ${AppFormatters.rupiah(p.costPrice)}' : ''}'),
                  trailing: const Icon(Icons.add_circle_rounded,
                      color: AppColors.primary),
                  onTap: () => Navigator.pop(context, p),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
