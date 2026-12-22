import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../../../product/presentation/widgets/qty_input.dart';
import '../../domain/entities/stock_adjustment.dart';
import '../bloc/stock_adjustment_bloc.dart';

String reasonLabel(StockAdjustmentReason reason) => switch (reason) {
      StockAdjustmentReason.damaged => 'Rusak',
      StockAdjustmentReason.lost => 'Hilang',
      StockAdjustmentReason.correction => 'Koreksi hitung',
      StockAdjustmentReason.other => 'Lainnya',
      StockAdjustmentReason.expired => 'Kedaluwarsa',
      StockAdjustmentReason.returnToSupplier => 'Retur ke supplier',
      StockAdjustmentReason.restock => 'Tambah stok',
    };

/// Reasons offered in stock opname ("Tambah stok" has its own dialog).
const opnameReasons = [
  StockAdjustmentReason.correction,
  StockAdjustmentReason.damaged,
  StockAdjustmentReason.expired,
  StockAdjustmentReason.lost,
  StockAdjustmentReason.returnToSupplier,
  StockAdjustmentReason.other,
];

class StockOpnamePage extends StatefulWidget {
  const StockOpnamePage({super.key});

  @override
  State<StockOpnamePage> createState() => _StockOpnamePageState();
}

class _StockOpnamePageState extends State<StockOpnamePage> {
  String _query = '';
  String? _pendingId;

  Product? _productOf(String id) => context
      .read<ProductBloc>()
      .state
      .products
      .where((p) => p.id == id)
      .firstOrNull;

  void _onAdjustmentState(BuildContext context, StockAdjustmentState state) {
    if (state.operationId != _pendingId) return;
    if (state.status == StockAdjustmentStatus.success) {
      _pendingId = null;
      context.read<ProductBloc>().add(LoadProducts());
      final a = state.last!;
      final p = _productOf(a.productId);
      showAppSnack(
          context,
          'Stok ${a.productName} jadi '
          '${p?.qtyWithUnit(a.newStock) ?? a.newStock}',
          tone: Tone.success);
    } else if (state.status == StockAdjustmentStatus.error) {
      _pendingId = null;
      showAppSnack(context, state.message ?? 'Gagal menyimpan',
          tone: Tone.danger);
    }
  }

  @override
  void initState() {
    super.initState();
    context.read<StockAdjustmentBloc>().add(LoadStockAdjustments());
  }

  Future<void> _adjust(Product product) async {
    final ctrl = TextEditingController(text: product.qtyInput(product.stock));
    // Weight products are counted in kg; the buttons step 100 g.
    final step = product.soldByWeight ? 100 : 1;
    final note = TextEditingController();
    var reason = StockAdjustmentReason.correction;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
        final counted = product.parseQty(ctrl.text) ?? product.stock;
        final delta = counted - product.stock;
        void setCount(int v) {
          ctrl.text = product.qtyInput(v < 0 ? 0 : v);
          setLocal(() {});
        }

        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(product.name,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(
                    product.trackStock
                        ? 'Stok di aplikasi: ${product.qtyWithUnit(product.stock)}'
                        : 'Stok belum dihitung. Hasil hitung jadi saldo awal.',
                    style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 18),
                const FieldLabel('Stok fisik hasil hitung'),
                Row(children: [
                  _RoundBtn(
                      Icons.remove_rounded, () => setCount(counted - step)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: ctrl,
                      autofocus: true,
                      textAlign: TextAlign.center,
                      keyboardType: qtyKeyboard(product),
                      inputFormatters: qtyFormatters(product),
                      decoration: InputDecoration(
                          suffixText: product.soldByWeight ? 'kg' : null),
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w800),
                      onChanged: (_) => setLocal(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _RoundBtn(Icons.add_rounded, () => setCount(counted + step)),
                ]),
                const SizedBox(height: 10),
                Center(
                  child: StatusBadge(
                    delta == 0
                        ? 'Tidak ada selisih'
                        : 'Selisih ${delta > 0 ? '+' : '−'}${product.qtyWithUnit(delta.abs())}',
                    tone: delta == 0
                        ? Tone.neutral
                        : delta > 0
                            ? Tone.success
                            : Tone.danger,
                  ),
                ),
                const SizedBox(height: 18),
                const FieldLabel('Alasan'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in opnameReasons)
                    ChoiceChip(
                      label: Text(reasonLabel(r)),
                      selected: reason == r,
                      onSelected: (_) => setLocal(() => reason = r),
                    ),
                ]),
                const SizedBox(height: 14),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: delta == 0 && product.trackStock
                      ? null
                      : () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Simpan Penyesuaian'),
                ),
              ],
            ),
          ),
        );
      }),
    );

    if (saved != true || !mounted) return;
    final id = const Uuid().v4();
    _pendingId = id;
    context
        .read<StockAdjustmentBloc>()
        .add(CommitStockChange(StockChangeRequest(
          operationId: id,
          productId: product.id,
          setCount: true,
          quantity: product.parseQty(ctrl.text) ?? product.stock,
          reason: reason,
          note: note.text.trim(),
          at: DateTime.now(),
        )));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<StockAdjustmentBloc, StockAdjustmentState>(
        listener: _onAdjustmentState,
        child: DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Stock Opname'),
              bottom: const TabBar(
                labelColor: AppColors.primaryDark,
                unselectedLabelColor: AppColors.muted,
                indicatorColor: AppColors.primary,
                indicatorSize: TabBarIndicatorSize.label,
                labelStyle: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontWeight: FontWeight.w700,
                    fontSize: 14),
                tabs: [Tab(text: 'Hitung stok'), Tab(text: 'Riwayat')],
              ),
            ),
            body: TabBarView(children: [_adjustTab(), _historyTab()]),
          ),
        ));
  }

  Widget _adjustTab() {
    return BlocBuilder<ProductBloc, ProductState>(
      builder: (context, state) {
        final q = _query.toLowerCase();
        final products = state.products
            .where((p) => p.name.toLowerCase().contains(q))
            .toList()
          ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Cari produk',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 12),
            if (products.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'Tidak ada produk',
                  message: 'Tambahkan produk terlebih dulu.',
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final (i, p) in products.indexed) ...[
                    if (i > 0) const Divider(indent: 16, endIndent: 16),
                    InkWell(
                      onTap: () => _adjust(p),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        child: Row(children: [
                          Expanded(
                            child: Text(p.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink)),
                          ),
                          Text(
                              p.trackStock
                                  ? p.qtyWithUnit(p.stock)
                                  : 'Tidak dihitung',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.muted)),
                          const SizedBox(width: 8),
                          const Icon(Icons.edit_note_rounded,
                              color: AppColors.primary),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ),
          ],
        );
      },
    );
  }

  Widget _historyTab() {
    return BlocBuilder<StockAdjustmentBloc, StockAdjustmentState>(
      builder: (context, state) {
        if (state.status == StockAdjustmentStatus.loading &&
            state.adjustments.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.adjustments.isEmpty) {
          return const EmptyState(
            icon: Icons.history_rounded,
            title: 'Belum ada riwayat',
            message: 'Setiap penyesuaian stok akan tercatat di sini.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: state.adjustments.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final a = state.adjustments[i];
            final up = a.delta > 0;
            final p = _productOf(a.productId);
            String q(int v) => p?.qtyText(v) ?? '$v';
            return AppCard(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                IconBox(
                    up ? Icons.north_east_rounded : Icons.south_east_rounded,
                    tone: up ? Tone.success : Tone.danger,
                    size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.productName,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink)),
                      const SizedBox(height: 2),
                      Text(
                          '${reasonLabel(a.reason)} · ${AppFormatters.dateTime(a.createdAt)}',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.muted)),
                      if (a.note.isNotEmpty)
                        Text(a.note,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.body)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${up ? '+' : '−'}${q(a.delta.abs())}',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: up ? AppColors.success : AppColors.danger)),
                    Text('${q(a.previousStock)} → ${q(a.newStock)}',
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.muted)),
                  ],
                ),
              ]),
            );
          },
        );
      },
    );
  }
}

class _RoundBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _RoundBtn(this.icon, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primarySoft,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(icon, color: AppColors.primaryDark)),
      ),
    );
  }
}
