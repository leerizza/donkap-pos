import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/purchase.dart';
import '../bloc/purchase_bloc.dart';

class PurchaseListPage extends StatelessWidget {
  const PurchaseListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PurchaseBloc, PurchaseState>(
      builder: (context, state) {
        final now = DateTime.now();
        final monthStart = DateTime(now.year, now.month);
        final thisMonth = state.purchases
            .where((p) => !p.createdAt.isBefore(monthStart))
            .fold(0.0, (s, p) => s + p.total);
        return Scaffold(
          appBar: AppBar(title: const Text('Barang Masuk')),
          floatingActionButton: state.purchases.isEmpty
              ? null
              : FloatingActionButton.extended(
                  heroTag: null,
                  onPressed: () => context.push('/purchases/new'),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Catat'),
                ),
          body: state.purchases.isEmpty
              ? EmptyState(
                  icon: Icons.local_shipping_outlined,
                  title: 'Belum ada barang masuk',
                  message:
                      'Catat belanja dari supplier: stok bertambah otomatis dan harga modal dihitung rata-rata.',
                  action: FilledButton.icon(
                    onPressed: () => context.push('/purchases/new'),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Catat barang masuk'),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    StatTile(
                      label: 'Belanja stok bulan ini',
                      value: AppFormatters.rupiah(thisMonth),
                      icon: Icons.shopping_bag_rounded,
                      tone: Tone.info,
                    ),
                    const SizedBox(height: 16),
                    const SectionTitle('Riwayat'),
                    for (final p in state.purchases) ...[
                      _PurchaseCard(p),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class _PurchaseCard extends StatelessWidget {
  final Purchase purchase;
  const _PurchaseCard(this.purchase);

  @override
  Widget build(BuildContext context) {
    final p = purchase;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          leading: const IconBox(Icons.local_shipping_rounded,
              tone: Tone.info, size: 38),
          title: Text(p.supplier.isEmpty ? 'Tanpa supplier' : p.supplier,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
              '${AppFormatters.dateTime(p.createdAt)} · ${p.itemCount} pcs',
              style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          trailing: Text(AppFormatters.rupiah(p.total),
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: AppColors.ink)),
          children: [
            for (final i in p.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Expanded(
                      child: Text(
                          i.byWeight
                              ? '${i.qtyText} ${i.productName}'
                              : '${i.quantity}× ${i.productName}',
                          style: const TextStyle(color: AppColors.body))),
                  Text(
                      i.unitCost > 0
                          ? AppFormatters.rupiah(i.total)
                          : 'harga -',
                      style: const TextStyle(color: AppColors.muted)),
                ]),
              ),
            if (p.note.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(p.note,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          color: AppColors.muted)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
