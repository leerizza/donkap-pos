import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/data/hive_database.dart';
import '../../data/stock_tracking_migration.dart';
import '../../../stock_opname/domain/entities/stock_adjustment.dart';
import '../../../stock_opname/presentation/bloc/stock_adjustment_bloc.dart';
import '../../domain/entities/product.dart';
import '../bloc/product_bloc.dart';
import '../widgets/qty_input.dart';

class ProductListPage extends StatefulWidget {
  const ProductListPage({super.key});

  @override
  State<ProductListPage> createState() => _ProductListPageState();
}

class _ProductListPageState extends State<ProductListPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _lowOnly = false;
  bool _untrackedOnly = false;
  bool _migrationNotice = (HiveDatabase.settingsBox
              .get(StockTrackingMigration.untrackedCountKey) as int? ??
          0) >
      0;
  String? _category;
  String? _appliedFilterParam;
  String? _pendingStockId;

  void _onStockChange(BuildContext context, StockAdjustmentState state) {
    if (state.operationId != _pendingStockId) return;
    if (state.status == StockAdjustmentStatus.success) {
      _pendingStockId = null;
      context.read<ProductBloc>().add(LoadProducts());
      final a = state.last!;
      showAppSnack(context, 'Stok ${a.productName} jadi ${a.newStock}',
          tone: Tone.success);
    } else if (state.status == StockAdjustmentStatus.error) {
      _pendingStockId = null;
      showAppSnack(context, state.message ?? 'Gagal menyimpan',
          tone: Tone.danger);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final filter = GoRouterState.of(context).uri.queryParameters['filter'];
    if (filter != _appliedFilterParam) {
      _appliedFilterParam = filter;
      if (filter == 'low') _lowOnly = true;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final barcode = await context.push<String>('/scanner');
    if (barcode == null || barcode.isEmpty || !mounted) return;
    final products = context.read<ProductBloc>().state.products;
    final match = products.where((p) => p.barcode == barcode).firstOrNull;
    if (match != null) {
      _openActions(match);
    } else {
      final add = await showConfirmDialog(context,
          title: 'Barcode belum terdaftar',
          message:
              'Barcode $barcode belum ada di daftar produk. Tambah sekarang?',
          confirmLabel: 'Tambah');
      if (add && mounted) context.push('/products/add', extra: barcode);
    }
  }

  void _openActions(Product p) {
    showModalBottomSheet(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.name,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                  '${AppFormatters.rupiah(p.price)}${p.soldByWeight ? '/kg' : ''} · ${p.trackStock ? 'Stok ${p.qtyText(p.stock)}' : 'Stok tidak dihitung'}'
                  '${p.barcode.isNotEmpty ? ' · ${p.barcode}' : ''}',
                  style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 16),
              MenuGroup(children: [
                MenuTile(
                  icon: Icons.add_box_rounded,
                  tone: Tone.success,
                  title: 'Tambah stok',
                  subtitle: 'Barang baru datang',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _restock(p);
                  },
                ),
                MenuTile(
                  icon: Icons.history_rounded,
                  title: 'Riwayat stok',
                  subtitle: 'Semua barang masuk, keluar, dan penyesuaian',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    context.push('/products/history', extra: p);
                  },
                ),
                MenuTile(
                  icon: Icons.edit_rounded,
                  title: 'Ubah produk',
                  subtitle: 'Nama, harga, kategori',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    context.push('/products/edit/${p.id}', extra: p);
                  },
                ),
                MenuTile(
                  icon: Icons.delete_outline_rounded,
                  tone: Tone.danger,
                  title: 'Hapus produk',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _delete(p);
                  },
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _restock(Product p) async {
    final ctrl = TextEditingController();
    final amount = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
        final add = p.parseQty(ctrl.text) ?? 0;
        return AlertDialog(
          title: const Text('Tambah stok'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: AppColors.ink)),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: qtyKeyboard(p),
                inputFormatters: qtyFormatters(p),
                decoration: InputDecoration(
                    labelText: 'Jumlah masuk', suffixText: p.unitLabel),
                onChanged: (_) => setLocal(() {}),
              ),
              const SizedBox(height: 12),
              Text('Stok: ${p.qtyText(p.stock)} → ${p.qtyText(p.stock + add)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark)),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: add > 0 ? () => Navigator.pop(ctx, add) : null,
              child: const Text('Simpan'),
            ),
          ],
        );
      }),
    );
    if (amount != null && mounted) {
      final id = const Uuid().v4();
      _pendingStockId = id;
      context.read<StockAdjustmentBloc>().add(CommitStockChange(
          StockChangeRequest(
              operationId: id,
              productId: p.id,
              setCount: false,
              quantity: amount,
              reason: StockAdjustmentReason.restock,
              at: DateTime.now())));
    }
  }

  Future<void> _delete(Product p) async {
    final ok = await showConfirmDialog(context,
        title: 'Hapus produk?',
        message: '"${p.name}" akan dihapus dari daftar produk.',
        confirmLabel: 'Hapus',
        destructive: true);
    if (ok && mounted) context.read<ProductBloc>().add(DeleteProduct(p.id));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<StockAdjustmentBloc, StockAdjustmentState>(
        listener: _onStockChange,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Produk'),
            actions: [
              IconButton(
                tooltip: 'Stock opname',
                onPressed: () => context.push('/stock-opname'),
                icon: const Icon(Icons.fact_check_outlined),
              ),
              const SizedBox(width: 4),
            ],
          ),
          floatingActionButton: context
                  .select<ProductBloc, bool>((b) => b.state.products.isNotEmpty)
              ? FloatingActionButton.extended(
                  heroTag: null,
                  onPressed: () => context.push('/products/add'),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Produk'),
                )
              : null,
          body: BlocConsumer<ProductBloc, ProductState>(
            listenWhen: (p, c) => c.message != null && c.message != p.message,
            listener: (context, state) {
              if (state.status == ProductStatus.error) {
                showAppSnack(context, state.message!, tone: Tone.danger);
              } else if (state.status == ProductStatus.success) {
                showAppSnack(context, state.message!, tone: Tone.success);
              }
            },
            builder: (context, state) {
              final products = state.products;
              if (products.isEmpty) {
                if (state.status == ProductStatus.loading ||
                    state.status == ProductStatus.initial) {
                  return const Center(child: CircularProgressIndicator());
                }
                return EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'Belum ada produk',
                  message:
                      'Tambahkan barang dagangan agar bisa di-scan saat transaksi.',
                  action: FilledButton.icon(
                    onPressed: () => context.push('/products/add'),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Tambah produk pertama'),
                  ),
                );
              }

              final lowCount = products.where((p) => p.isLowStock).length;
              final untrackedCount =
                  products.where((p) => !p.trackStock).length;
              final categories = products
                  .map((p) => p.category)
                  .where((c) => c.isNotEmpty)
                  .toSet()
                  .toList()
                ..sort();
              final q = _query.toLowerCase();
              final filtered = products.where((p) {
                if (_lowOnly && !p.isLowStock) {
                  return false;
                }
                if (_untrackedOnly && p.trackStock) return false;
                if (_category != null && p.category != _category) return false;
                return q.isEmpty ||
                    p.name.toLowerCase().contains(q) ||
                    p.barcode.toLowerCase().contains(q);
              }).toList()
                ..sort((a, b) {
                  if (_lowOnly) return a.stock.compareTo(b.stock);
                  return a.name.toLowerCase().compareTo(b.name.toLowerCase());
                });

              return Column(
                children: [
                  if (_migrationNotice && untrackedCount > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: InfoBanner(
                        icon: Icons.inventory_2_outlined,
                        tone: Tone.info,
                        message:
                            '$untrackedCount produk lama berstok 0 kini tidak dihitung stoknya. Periksa, lalu nyalakan "Hitung stok" bila perlu.',
                        actionLabel: 'Lihat',
                        onTap: () => setState(() => _untrackedOnly = true),
                        onClose: () {
                          HiveDatabase.settingsBox
                              .delete(StockTrackingMigration.untrackedCountKey);
                          setState(() => _migrationNotice = false);
                        },
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Cari nama atau barcode',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: IconButton(
                          tooltip: 'Scan barcode',
                          onPressed: _scan,
                          icon: const Icon(Icons.qr_code_scanner_rounded,
                              color: AppColors.primary),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 50,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      children: [
                        if (lowCount > 0)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              avatar: Icon(Icons.warning_amber_rounded,
                                  size: 16,
                                  color: _lowOnly
                                      ? AppColors.warning
                                      : AppColors.muted),
                              label: Text('Stok menipis ($lowCount)'),
                              selected: _lowOnly,
                              selectedColor: AppColors.warningSoft,
                              side: BorderSide(
                                  color: _lowOnly
                                      ? AppColors.warning
                                      : AppColors.border),
                              onSelected: (v) => setState(() => _lowOnly = v),
                            ),
                          ),
                        if (untrackedCount > 0)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label:
                                  Text('Stok tidak dihitung ($untrackedCount)'),
                              selected: _untrackedOnly,
                              onSelected: (v) =>
                                  setState(() => _untrackedOnly = v),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('Semua (${products.length})'),
                            selected: _category == null,
                            onSelected: (_) => setState(() => _category = null),
                          ),
                        ),
                        for (final c in categories)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(c),
                              selected: _category == c,
                              onSelected: (_) => setState(
                                  () => _category = _category == c ? null : c),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? const EmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'Tidak ada yang cocok',
                            message: 'Ubah kata kunci atau filter.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.only(top: 4, bottom: 96),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const ColoredBox(
                                color: AppColors.surface,
                                child: Divider(indent: 16)),
                            itemBuilder: (_, i) => _ProductCard(
                              product: filtered[i],
                              onTap: () => _openActions(filtered[i]),
                            ),
                          ),
                  ),
                ],
              );
            },
          ),
        ));
  }
}

class _ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  const _ProductCard({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = product;
    final (stockLabel, stockColor) = !p.trackStock
        ? ('Tidak dihitung', AppColors.muted)
        : p.stock <= 0
            ? ('Habis', AppColors.danger)
            : p.isLowStock
                ? ('Sisa ${p.qtyText(p.stock)}', AppColors.warning)
                : ('Stok ${p.qtyText(p.stock)}', AppColors.body);
    final details = [
      if (p.category.isNotEmpty) p.category,
      if (p.barcode.isNotEmpty) p.barcode,
      if (!p.hasCost) 'modal belum diisi',
    ].join(' · ');

    return Material(
      color: AppColors.surface,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text(p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 8),
                Text(
                    p.soldByWeight
                        ? '${AppFormatters.rupiah(p.price)}/kg'
                        : AppFormatters.rupiah(p.price),
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink)),
              ]),
              const SizedBox(height: 2),
              Row(children: [
                Expanded(
                  child: Text(details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12.5, color: AppColors.muted)),
                ),
                const SizedBox(width: 8),
                Text(stockLabel,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: stockColor)),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
