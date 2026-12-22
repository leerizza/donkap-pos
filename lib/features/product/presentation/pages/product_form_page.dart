import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_constants.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/catalog/barcode_lookup.dart';
import '../../domain/entities/product.dart';
import '../bloc/product_bloc.dart';

/// Add a product (no [product]) or edit an existing one.
class ProductFormPage extends StatefulWidget {
  final Product? product;
  final String? initialBarcode;

  /// Suggests a name for an unknown barcode (new products only).
  final BarcodeLookup? lookup;

  const ProductFormPage(
      {super.key, this.product, this.initialBarcode, this.lookup});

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
      text: widget.product?.qtyInput(widget.product!.stock) ?? '');
  late bool _byWeight = widget.product?.soldByWeight ?? false;
  late bool _quick = widget.product?.quickButton ?? false;
  late String _category = widget.product?.category ?? '';
  late bool _trackStock = widget.product?.trackStock ?? true;
  late final _wsQty = TextEditingController(
      text: (widget.product?.wholesaleMinQty ?? 0) > 1
          ? '${widget.product!.wholesaleMinQty}'
          : '');
  late final _wsPrice =
      TextEditingController(text: _money(widget.product?.wholesalePrice));
  late final _unit = TextEditingController(text: widget.product?.unit);
  late List<ProductUnit> _units = [...?widget.product?.units];
  late bool _showExtra = (widget.product?.hasWholesale ?? false) ||
      (widget.product?.units.isNotEmpty ?? false);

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
      _unit
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _unitLabel =>
      _unit.text.trim().isEmpty ? 'pcs' : _unit.text.trim();

  Future<void> _editUnit(int? index) async {
    final result = await showModalBottomSheet<(ProductUnit?,)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => UnitSheet(
          existing: index == null ? null : _units[index],
          baseUnit: _unitLabel,
          others: [
            for (final (i, u) in _units.indexed)
              if (i != index) u.name.toLowerCase()
          ]),
    );
    if (result == null) return;
    setState(() {
      final u = result.$1;
      if (index == null) {
        if (u != null) _units = [..._units, u];
      } else {
        _units = [..._units]..removeAt(index);
        if (u != null) _units.insert(index, u);
      }
    });
  }

  Future<void> _scan() async {
    final code = await context.push<String>('/scanner');
    if (code != null && code.isNotEmpty) {
      setState(() => _barcode.text = code);
      _suggestFor(code);
    }
  }

  BarcodeSuggestion? _suggestion;
  bool _looking = false;
  String _lookedUp = '';

  @override
  void initState() {
    super.initState();
    final code = widget.initialBarcode;
    if (code != null && code.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _suggestFor(code));
    }
  }

  Future<void> _suggestFor(String code) async {
    final lookup = widget.lookup;
    code = code.trim();
    if (lookup == null || _isEdit || code == _lookedUp) return;
    _lookedUp = code;
    setState(() {
      _looking = true;
      _suggestion = null;
    });
    final s = await lookup.lookup(code);
    if (!mounted || _barcode.text.trim() != code) return;
    setState(() {
      _looking = false;
      _suggestion = s;
    });
  }

  void _useSuggestion() {
    final s = _suggestion!;
    setState(() {
      _name.text = s.name;
      if (_category.isEmpty && s.category.isNotEmpty) _category = s.category;
      _suggestion = null;
    });
  }

  /// Sales may have changed stock while this form was open: keep the
  /// current stock unless the user edited the field.
  int _stockToSave(List<Product> products) {
    final typed = _stockTyped ?? 0;
    final original = widget.product;
    if (original == null ||
        original.soldByWeight != _byWeight ||
        typed != original.stock) {
      return typed;
    }
    return products.where((p) => p.id == original.id).firstOrNull?.stock ??
        typed;
  }

  /// The stock field in base units: kg → grams for a weight product.
  int? get _stockTyped =>
      Product(id: '', name: '', barcode: '', price: 0, soldByWeight: _byWeight)
          .parseQty(_stock.text.isEmpty ? '0' : _stock.text);

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final barcode = _barcode.text.trim();
    final products = context.read<ProductBloc>().state.products;
    final units = _byWeight ? const <ProductUnit>[] : _units;
    final own = [barcode, ...units.map((u) => u.barcode)]
        .where((b) => b.isNotEmpty)
        .toList();
    final repeated = own.where((b) => own.indexOf(b) != own.lastIndexOf(b));
    final taken = own.where((b) => products
        .any((p) => p.id != widget.product?.id && p.allBarcodes.contains(b)));
    final clash = repeated.followedBy(taken).firstOrNull;
    if (clash != null) {
      showAppSnack(context, 'Barcode $clash sudah dipakai', tone: Tone.danger);
      return;
    }

    final base = widget.product ??
        Product(id: const Uuid().v4(), name: '', barcode: '', price: 0);
    final first = units.firstOrNull;
    final product = base.copyWith(
      name: _name.text.trim(),
      barcode: barcode,
      price: AppFormatters.parseMoney(_price.text),
      costPrice: AppFormatters.parseMoney(_cost.text),
      stock: _stockToSave(products),
      trackStock: _trackStock,
      category: _category,
      wholesaleMinQty: _byWeight ? 0 : int.tryParse(_wsQty.text) ?? 0,
      wholesalePrice: _byWeight ? 0 : AppFormatters.parseMoney(_wsPrice.text),
      packName: first?.name ?? '',
      packSize: first?.size ?? 0,
      unit: _unit.text.trim(),
      extraUnits: units,
      soldByWeight: _byWeight,
      quickButton: _quick,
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
                  onFieldSubmitted: _suggestFor,
                  onTapOutside: (_) {
                    if (_barcode.text.trim().isNotEmpty) {
                      _suggestFor(_barcode.text);
                    }
                  },
                ),
                if (_looking)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('Mencari nama produk…',
                        style:
                            TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  )
                else if (_suggestion != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_suggestion!.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink)),
                            Text('Saran nama dari ${_suggestion!.source}',
                                style: const TextStyle(
                                    fontSize: 12, color: AppColors.muted)),
                          ],
                        ),
                      ),
                      TextButton(
                          onPressed: _useSuggestion,
                          child: const Text('Pakai')),
                    ]),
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
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _quick,
                  onChanged: (v) => setState(() => _quick = v),
                  title: const Text('Tombol cepat di Kasir',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text(
                      'Untuk barang tanpa barcode: tinggal tekan di layar Kasir'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _section(
              'Harga',
              Icons.sell_rounded,
              [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _byWeight,
                  onChanged: (v) => setState(() => _byWeight = v),
                  title: const Text('Dijual per kg (timbangan)',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text(
                      'Beras, telur, gula curah… Bisa jual ¼ kg, ½ kg, atau sesuai uang pembeli. Total dibulatkan ke Rp 100.'),
                ),
                const SizedBox(height: 8),
                FieldLabel(_byWeight ? 'Harga jual per kg' : 'Harga jual'),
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
                  decoration: InputDecoration(
                      hintText: _byWeight
                          ? 'Harga beli per kg'
                          : 'Harga beli per pcs',
                      prefixText: 'Rp '),
                  onChanged: (_) => setState(() {}),
                ),
                if (price > 0 && cost > 0) ...[
                  const SizedBox(height: 12),
                  _MarginPreview(price: price, cost: cost),
                ],
              ],
            ),
            const SizedBox(height: 12),
            if (_byWeight)
              const SizedBox.shrink()
            else if (!_showExtra)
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
                const FieldLabel('Satuan',
                    hint: 'stok selalu dihitung dalam satuan dasar'),
                TextFormField(
                  controller: _unit,
                  decoration: const InputDecoration(
                      labelText: 'Satuan dasar', hintText: 'pcs'),
                  onChanged: (_) => setState(() {}),
                ),
                for (final (i, u) in _units.indexed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('1 ${u.name} = ${u.size} $_unitLabel',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([
                      u.price > 0
                          ? AppFormatters.rupiah(u.price)
                          : 'Harga ikut harga satuan',
                      if (u.barcode.isNotEmpty) 'barcode ${u.barcode}',
                    ].join(' · ')),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: () => _editUnit(i),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _editUnit(null),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Tambah satuan (Pak, Dus…)'),
                  ),
                ),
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
                    key: ValueKey(_byWeight),
                    controller: _stock,
                    keyboardType: _byWeight
                        ? const TextInputType.numberWithOptions(decimal: true)
                        : TextInputType.number,
                    inputFormatters: [
                      _byWeight
                          ? FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,/]'))
                          : FilteringTextInputFormatter.digitsOnly
                    ],
                    decoration: InputDecoration(
                        hintText: '0', suffixText: _byWeight ? 'kg' : 'pcs'),
                    validator: (v) => _stockTyped == null
                        ? 'Isi berat, cth. 25 atau 2,5'
                        : null,
                  ),
                  if (_isEdit && widget.product!.soldByWeight != _byWeight)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                          'Cara jual berubah: periksa lagi jumlah stok di atas.',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.warning)),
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

/// Add/edit one bigger unit. Pops `(unit,)`, or `(null,)` to remove it.
class UnitSheet extends StatefulWidget {
  final ProductUnit? existing;
  final String baseUnit;
  final List<String> others;

  const UnitSheet(
      {super.key,
      this.existing,
      required this.baseUnit,
      this.others = const []});

  @override
  State<UnitSheet> createState() => _UnitSheetState();
}

class _UnitSheetState extends State<UnitSheet> {
  final _key = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _size = TextEditingController(
      text: widget.existing == null ? '' : '${widget.existing!.size}');
  late final _price = TextEditingController(
      text: (widget.existing?.price ?? 0) > 0
          ? AppFormatters.number(widget.existing!.price)
          : '');
  late final _barcode = TextEditingController(text: widget.existing?.barcode);

  @override
  void dispose() {
    for (final c in [_name, _size, _price, _barcode]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_key.currentState!.validate()) return;
    Navigator.pop(context, (
      ProductUnit(
        name: _name.text.trim(),
        size: int.parse(_size.text),
        price: AppFormatters.parseMoney(_price.text),
        barcode: _barcode.text.trim(),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Form(
          key: _key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.existing == null ? 'Tambah satuan' : 'Ubah satuan',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final n in ProductUnit.presets)
                  ChoiceChip(
                    label: Text(n),
                    selected: _name.text == n,
                    onSelected: (_) => setState(() => _name.text = n),
                  ),
              ]),
              const SizedBox(height: 10),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nama satuan'),
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  final n = (v ?? '').trim();
                  if (n.isEmpty) return 'Isi nama satuan';
                  if (widget.others.contains(n.toLowerCase())) {
                    return 'Satuan $n sudah ada';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _size,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                    labelText:
                        'Isi 1 ${_name.text.trim().isEmpty ? 'satuan' : _name.text.trim()}',
                    suffixText: widget.baseUnit),
                validator: (v) => (int.tryParse(v ?? '') ?? 0) < 2
                    ? 'Isi minimal 2 ${widget.baseUnit}'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsInputFormatter()],
                decoration: const InputDecoration(
                    labelText: 'Harga jual per satuan ini (opsional)',
                    helperText: 'Kosongkan bila ikut harga satuan dasar',
                    prefixText: 'Rp '),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _barcode,
                decoration: InputDecoration(
                  labelText: 'Barcode satuan ini (opsional)',
                  suffixIcon: IconButton(
                    tooltip: 'Scan barcode',
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    onPressed: () async {
                      final code = await context.push<String>('/scanner');
                      if (code != null && code.isNotEmpty) {
                        setState(() => _barcode.text = code);
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _save, child: const Text('Simpan')),
              if (widget.existing != null)
                TextButton(
                  onPressed: () => Navigator.pop(context, (null,)),
                  style:
                      TextButton.styleFrom(foregroundColor: AppColors.danger),
                  child: const Text('Hapus satuan'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
