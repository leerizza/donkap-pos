import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_constants.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/product.dart';
import '../bloc/product_bloc.dart';

/// Add a product (no [product]) or edit an existing one.
class ProductFormPage extends StatefulWidget {
  final Product? product;
  final String? initialBarcode;

  const ProductFormPage({super.key, this.product, this.initialBarcode});

  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final _barcode = TextEditingController(
      text: widget.product?.barcode ?? widget.initialBarcode);
  late final _name = TextEditingController(text: widget.product?.name);
  late final _price =
      TextEditingController(text: _money(widget.product?.price));
  late final _cost =
      TextEditingController(text: _money(widget.product?.costPrice));
  late final _stock = TextEditingController(
      text: widget.product != null ? '${widget.product!.stock}' : '');
  late String _category = widget.product?.category ?? '';
  late bool _trackStock = widget.product?.trackStock ?? true;
  late final _wsQty = TextEditingController(
      text: (widget.product?.wholesaleMinQty ?? 0) > 1
          ? '${widget.product!.wholesaleMinQty}'
          : '');
  late final _wsPrice =
      TextEditingController(text: _money(widget.product?.wholesalePrice));
  late String _packName = widget.product?.packName ?? '';
  late final _packSize = TextEditingController(
      text: (widget.product?.packSize ?? 0) > 1
          ? '${widget.product!.packSize}'
          : '');
  late bool _showExtra = (widget.product?.hasWholesale ?? false) ||
      (widget.product?.hasPack ?? false);

  static const _packOptions = [
    'Dus',
    'Pak',
    'Renceng',
    'Slop',
    'Karton',
    'Lusin'
  ];

  bool get _isEdit => widget.product != null;

  static String _money(double? v) =>
      v == null || v <= 0 ? '' : AppFormatters.number(v);

  @override
  void dispose() {
    for (final c in [
      _barcode,
      _name,
      _price,
      _cost,
      _stock,
      _wsQty,
      _wsPrice,
      _packSize
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _scan() async {
    final code = await context.push<String>('/scanner');
    if (code != null && code.isNotEmpty) setState(() => _barcode.text = code);
  }

  /// Sales may have changed stock while this form was open: keep the
  /// current stock unless the user edited the field.
  int _stockToSave(List<Product> products) {
    final typed = int.tryParse(_stock.text) ?? 0;
    final original = widget.product;
    if (original == null || typed != original.stock) return typed;
    return products.where((p) => p.id == original.id).firstOrNull?.stock ??
        typed;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final barcode = _barcode.text.trim();
    final products = context.read<ProductBloc>().state.products;
    final duplicate = barcode.isNotEmpty &&
        products.any((p) => p.barcode == barcode && p.id != widget.product?.id);
    if (duplicate) {
      showAppSnack(context, 'Barcode $barcode sudah dipakai produk lain',
          tone: Tone.danger);
      return;
    }

    final product = Product(
      id: widget.product?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      barcode: barcode,
      price: AppFormatters.parseMoney(_price.text),
      costPrice: AppFormatters.parseMoney(_cost.text),
      stock: _stockToSave(products),
      trackStock: _trackStock,
      category: _category,
      wholesaleMinQty: int.tryParse(_wsQty.text) ?? 0,
      wholesalePrice: AppFormatters.parseMoney(_wsPrice.text),
      packName: (int.tryParse(_packSize.text) ?? 0) > 1 ? _packName : '',
      packSize: _packName.isEmpty ? 0 : int.tryParse(_packSize.text) ?? 0,
    );
    context
        .read<ProductBloc>()
        .add(_isEdit ? UpdateProduct(product) : AddProduct(product));
    context.pop();
  }

  Future<void> _delete() async {
    final ok = await showConfirmDialog(context,
        title: 'Hapus produk?',
        message: '"${widget.product!.name}" akan dihapus dari daftar produk.',
        confirmLabel: 'Hapus',
        destructive: true);
    if (ok && mounted) {
      context.read<ProductBloc>().add(DeleteProduct(widget.product!.id));
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final price = AppFormatters.parseMoney(_price.text);
    final cost = AppFormatters.parseMoney(_cost.text);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Ubah Produk' : 'Produk Baru'),
        actions: [
          if (_isEdit)
            IconButton(
              tooltip: 'Hapus',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline_rounded,
                  color: AppColors.danger),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            _section(
              'Informasi produk',
              Icons.inventory_2_rounded,
              [
                const FieldLabel('Nama produk'),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration:
                      const InputDecoration(hintText: 'cth. Indomie Goreng'),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Nama produk wajib diisi'
                      : null,
                ),
                const SizedBox(height: 16),
                const FieldLabel('Barcode', hint: 'opsional'),
                TextFormField(
                  controller: _barcode,
                  decoration: InputDecoration(
                    hintText: 'Scan atau ketik barcode',
                    suffixIcon: IconButton(
                      tooltip: 'Scan',
                      onPressed: _scan,
                      icon: const Icon(Icons.qr_code_scanner_rounded,
                          color: AppColors.primary),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const FieldLabel('Kategori'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in {
                      ...AppConstants.productCategories,
                      if (_category.isNotEmpty) _category
                    })
                      ChoiceChip(
                        label: Text(c),
                        selected: _category == c,
                        onSelected: (s) =>
                            setState(() => _category = s ? c : ''),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            _section(
              'Harga',
              Icons.sell_rounded,
              [
                const FieldLabel('Harga jual'),
                TextFormField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  inputFormatters: [ThousandsInputFormatter()],
                  decoration:
                      const InputDecoration(hintText: '0', prefixText: 'Rp '),
                  onChanged: (_) => setState(() {}),
                  validator: (v) => AppFormatters.parseMoney(v ?? '') <= 0
                      ? 'Harga jual wajib diisi'
                      : null,
                ),
                const SizedBox(height: 16),
                const FieldLabel('Harga modal', hint: 'untuk hitung untung'),
                TextFormField(
                  controller: _cost,
                  keyboardType: TextInputType.number,
                  inputFormatters: [ThousandsInputFormatter()],
                  decoration: const InputDecoration(
                      hintText: 'Harga beli per pcs', prefixText: 'Rp '),
                  onChanged: (_) => setState(() {}),
                ),
                if (price > 0 && cost > 0) ...[
                  const SizedBox(height: 12),
                  _MarginPreview(price: price, cost: cost),
                ],
              ],
            ),
            const SizedBox(height: 12),
            if (!_showExtra)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _showExtra = true),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Harga grosir & satuan dus/pak'),
                ),
              )
            else
              _section('Grosir & satuan besar', Icons.layers_rounded, [
                const Text(
                    'Opsional. Harga grosir otomatis dipakai di kasir saat jumlah beli mencapai minimal.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Min. beli'),
                          TextFormField(
                            controller: _wsQty,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
                            decoration: const InputDecoration(
                                hintText: '10', suffixText: 'pcs'),
                            onChanged: (_) => setState(() {}),
                            validator: (v) {
                              final q = int.tryParse(v ?? '') ?? 0;
                              final wp =
                                  AppFormatters.parseMoney(_wsPrice.text);
                              if (wp > 0 && q < 2) return 'Min. 2';
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Harga grosir/pcs'),
                          TextFormField(
                            controller: _wsPrice,
                            keyboardType: TextInputType.number,
                            inputFormatters: [ThousandsInputFormatter()],
                            decoration: const InputDecoration(
                                hintText: '0', prefixText: 'Rp '),
                            onChanged: (_) => setState(() {}),
                            validator: (v) {
                              final wp = AppFormatters.parseMoney(v ?? '');
                              final q = int.tryParse(_wsQty.text) ?? 0;
                              if (q > 1 && wp <= 0) return 'Isi harga';
                              if (wp > 0 && wp >= price) {
                                return 'Harus < harga jual';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const FieldLabel('Satuan besar', hint: 'untuk tambah cepat'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final n in {
                    ..._packOptions,
                    if (_packName.isNotEmpty) _packName
                  })
                    ChoiceChip(
                      label: Text(n),
                      selected: _packName == n,
                      onSelected: (sel) =>
                          setState(() => _packName = sel ? n : ''),
                    ),
                ]),
                if (_packName.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _packSize,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Isi 1 $_packName',
                      suffixText: 'pcs',
                    ),
                    validator: (v) => (int.tryParse(v ?? '') ?? 0) < 2
                        ? 'Isi minimal 2 pcs'
                        : null,
                  ),
                ],
              ]),
            const SizedBox(height: 12),
            _section(
              'Stok',
              Icons.warehouse_rounded,
              [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _trackStock,
                  onChanged: (v) => setState(() => _trackStock = v),
                  title: const Text('Hitung stok',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(_trackStock
                      ? 'Tidak bisa dijual melebihi stok'
                      : 'Bisa dijual tanpa batas stok'),
                ),
                if (_trackStock) ...[
                  const SizedBox(height: 8),
                  FieldLabel(_isEdit ? 'Jumlah stok' : 'Stok awal'),
                  TextFormField(
                    controller: _stock,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration:
                        const InputDecoration(hintText: '0', suffixText: 'pcs'),
                  ),
                ],
                if (_isEdit && _trackStock) ...[
                  const SizedBox(height: 8),
                  const Text(
                      'Untuk koreksi stok dengan alasan (rusak/hilang), pakai Stock Opname.',
                      style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.check_rounded),
          label: Text(_isEdit ? 'Simpan Perubahan' : 'Simpan Produk'),
        ),
      ),
    );
  }

  Widget _section(String title, IconData icon, List<Widget> children) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            IconBox(icon, size: 32),
            const SizedBox(width: 10),
            Text(title,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _MarginPreview extends StatelessWidget {
  final double price;
  final double cost;

  const _MarginPreview({required this.price, required this.cost});

  @override
  Widget build(BuildContext context) {
    final margin = price - cost;
    final pct = margin / price * 100;
    final tone = margin > 0 ? Tone.success : Tone.danger;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tone.soft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(
              margin > 0
                  ? Icons.trending_up_rounded
                  : Icons.trending_down_rounded,
              color: tone.color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(margin > 0 ? 'Untung per pcs' : 'Rugi per pcs',
                style:
                    TextStyle(fontWeight: FontWeight.w700, color: tone.color)),
          ),
          Text(
              '${AppFormatters.rupiah(margin.abs())} (${pct.toStringAsFixed(0)}%)',
              style: TextStyle(fontWeight: FontWeight.w800, color: tone.color)),
        ],
      ),
    );
  }
}
