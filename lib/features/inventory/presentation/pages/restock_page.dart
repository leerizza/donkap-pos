import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../../../transaction/presentation/bloc/transaction_bloc.dart';
import '../../domain/restock.dart';

/// Deterministic restock advice from the last 30 days of sales.
class RestockPage extends StatelessWidget {
  const RestockPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.watch<TransactionBloc>().state;
    final advice = RestockAdvice.compute(
      context.watch<ProductBloc>().state.products,
      t is TransactionLoaded ? t.transactions : const [],
      DateTime.now(),
    );

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Saran belanja'),
          bottom: TabBar(tabs: [
            Tab(text: 'Perlu dibeli (${advice.toBuy.length})'),
            const Tab(text: 'Paling laku'),
            Tab(text: 'Jarang laku (${advice.slowMovers.length})'),
          ], isScrollable: true, tabAlignment: TabAlignment.start),
        ),
        body: TabBarView(children: [
          _List(
            lines: advice.toBuy,
            empty: 'Semua stok masih cukup.',
            basis:
                'Barang habis, sisa ≤ 5, atau cukup kurang dari ${RestockAdvice.warnDays} hari. '
                'Saran beli = rata-rata terjual per hari (${RestockAdvice.windowDays} hari terakhir) × ${RestockAdvice.targetDays} hari − stok sekarang.',
            showSuggestion: true,
          ),
          _List(
            lines: advice.bestSellers,
            empty: 'Belum ada penjualan 30 hari terakhir.',
            basis:
                '10 barang dengan jumlah terjual terbanyak dalam ${RestockAdvice.windowDays} hari terakhir (penjualan batal tidak dihitung).',
          ),
          _List(
            lines: advice.slowMovers,
            empty: 'Tidak ada barang yang diam.',
            basis:
                'Barang yang stoknya dihitung, masih ada, tapi tidak terjual sama sekali dalam ${RestockAdvice.windowDays} hari terakhir.',
          ),
        ]),
      ),
    );
  }
}

class _List extends StatelessWidget {
  final List<RestockLine> lines;
  final String empty;
  final String basis;
  final bool showSuggestion;

  const _List({
    required this.lines,
    required this.empty,
    required this.basis,
    this.showSuggestion = false,
  });

  String _detail(RestockLine l) {
    final p = l.product;
    return [
      p.trackStock ? 'Stok ${p.qtyText(p.stock)}' : 'Stok tidak dihitung',
      'Terjual ${p.qtyText(l.sold)} / 30 hari',
      if (l.daysLeft != null && p.trackStock)
        l.daysLeft! < 1
            ? 'habis < 1 hari'
            : 'cukup ±${l.daysLeft!.floor()} hari',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: InfoBanner(
              icon: Icons.info_outline_rounded,
              tone: Tone.info,
              message: basis),
        ),
        if (lines.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(empty,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted)),
          )
        else
          ColoredBox(
            color: AppColors.surface,
            child: Column(children: [
              for (final (i, l) in lines.indexed) ...[
                if (i > 0) const Divider(indent: 16),
                InkWell(
                  onTap: () =>
                      context.push('/products/history', extra: l.product),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.product.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink)),
                            Text(_detail(l),
                                style: TextStyle(
                                    fontSize: 12.5,
                                    color: l.product.trackStock &&
                                            l.product.stock <= 0
                                        ? AppColors.danger
                                        : AppColors.muted)),
                          ],
                        ),
                      ),
                      if (showSuggestion) ...[
                        const SizedBox(width: 8),
                        Text(
                            l.suggested > 0
                                ? 'Beli ${l.product.soldByWeight ? l.product.qtyText(l.suggested) : AppFormatters.number(l.suggested)}'
                                : 'Belum ada data',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: l.suggested > 0
                                    ? AppColors.ink
                                    : AppColors.muted)),
                      ],
                    ]),
                  ),
                ),
              ],
            ]),
          ),
      ],
    );
  }
}
