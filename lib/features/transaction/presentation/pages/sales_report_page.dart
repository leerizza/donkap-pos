import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/utils/export_service.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../expense/presentation/bloc/expense_bloc.dart';
import '../../domain/entities/transaction.dart';
import '../bloc/transaction_bloc.dart';

enum _Period { today, week, month, all }

extension on _Period {
  /// Inclusive start of the period; null = no lower bound.
  DateTime? start(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return switch (this) {
      _Period.today => today,
      _Period.week => today.subtract(const Duration(days: 6)),
      _Period.month => DateTime(now.year, now.month),
      _Period.all => null,
    };
  }

  String get label => switch (this) {
        _Period.today => 'Hari ini',
        _Period.week => '7 hari',
        _Period.month => 'Bulan ini',
        _Period.all => 'Semua',
      };
}

class SalesReportPage extends StatefulWidget {
  const SalesReportPage({super.key});

  @override
  State<SalesReportPage> createState() => _SalesReportPageState();
}

class _SalesReportPageState extends State<SalesReportPage> {
  _Period _period = _Period.today;
  bool _exporting = false;

  List<Transaction> _inPeriod(List<Transaction> all) {
    final start = _period.start(DateTime.now());
    return start == null
        ? all
        : all.where((t) => !t.createdAt.isBefore(start)).toList();
  }

  Future<void> _export(List<Transaction> sales) async {
    if (sales.isEmpty) {
      showAppSnack(context, 'Belum ada transaksi di periode ini');
      return;
    }
    final format = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ekspor laporan · ${_period.label}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('${sales.length} transaksi',
                  style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 16),
              MenuGroup(children: [
                MenuTile(
                  icon: Icons.table_chart_rounded,
                  tone: Tone.success,
                  title: 'Excel (.xlsx)',
                  subtitle: 'Bisa diolah di Excel / Google Sheets',
                  onTap: () => Navigator.pop(ctx, 'xlsx'),
                ),
                MenuTile(
                  icon: Icons.picture_as_pdf_rounded,
                  tone: Tone.danger,
                  title: 'PDF',
                  subtitle: 'Siap dicetak atau dikirim',
                  onTap: () => Navigator.pop(ctx, 'pdf'),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
    if (format == null) return;
    setState(() => _exporting = true);
    final service = ExportService();
    if (format == 'xlsx') {
      await service.exportExcel(sales, _period.label);
    } else {
      await service.exportPdf(sales, _period.label);
    }
    if (mounted) setState(() => _exporting = false);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TransactionBloc, TransactionState>(
      builder: (context, state) {
        final all = state is TransactionLoaded
            ? state.transactions
            : const <Transaction>[];
        final inPeriod = _inPeriod(all);
        final sales = inPeriod.where((t) => !t.isVoided).toList();

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Laporan'),
              actions: [
                if (_exporting)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                else
                  IconButton(
                    tooltip: 'Ekspor',
                    onPressed: () => _export(sales),
                    icon: const Icon(Icons.ios_share_rounded),
                  ),
                const SizedBox(width: 4),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(104),
                child: Column(
                  children: [
                    SizedBox(
                      height: 52,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        children: [
                          for (final p in _Period.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(p.label),
                                selected: _period == p,
                                onSelected: (_) => setState(() => _period = p),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const TabBar(
                      labelColor: AppColors.primaryDark,
                      unselectedLabelColor: AppColors.muted,
                      indicatorColor: AppColors.primary,
                      indicatorSize: TabBarIndicatorSize.label,
                      labelStyle: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontWeight: FontWeight.w700,
                          fontSize: 14),
                      tabs: [Tab(text: 'Ringkasan'), Tab(text: 'Transaksi')],
                    ),
                  ],
                ),
              ),
            ),
            body: state is TransactionLoading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    children: [
                      _SummaryView(sales: sales, period: _period),
                      _HistoryView(transactions: inPeriod),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

// ── Ringkasan ────────────────────────────────────────────────────────────────

class _SummaryView extends StatelessWidget {
  final List<Transaction> sales;
  final _Period period;

  const _SummaryView({required this.sales, required this.period});

  @override
  Widget build(BuildContext context) {
    if (sales.isEmpty) {
      return const EmptyState(
        icon: Icons.insights_rounded,
        title: 'Belum ada penjualan',
        message: 'Penjualan di periode ini akan muncul di sini.',
      );
    }

    final revenue = sales.fold(0.0, (s, t) => s + t.totalAmount);
    final profit = sales.fold(0.0, (s, t) => s + t.profit);
    final unknownCost = sales.where((t) => t.hasUnknownCost).length;
    final itemsSold = sales.fold(0, (s, t) => s + t.itemCount);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.45,
          children: [
            StatTile(
              label: 'Omzet',
              value: AppFormatters.rupiah(revenue),
              icon: Icons.payments_rounded,
            ),
            StatTile(
              label: unknownCost > 0 ? 'Perkiraan laba kotor' : 'Laba kotor',
              value: AppFormatters.rupiah(profit),
              icon: Icons.trending_up_rounded,
              tone: profit >= 0 ? Tone.success : Tone.danger,
              caption: unknownCost > 0
                  ? '$unknownCost trx tanpa modal'
                  : revenue > 0
                      ? 'Margin ${(profit / revenue * 100).toStringAsFixed(0)}%'
                      : null,
            ),
            StatTile(
              label: 'Transaksi',
              value: '${sales.length}',
              icon: Icons.receipt_long_rounded,
              tone: Tone.info,
              caption: '$itemsSold barang terjual',
            ),
            StatTile(
              label: 'Rata-rata',
              value: AppFormatters.rupiah(revenue / sales.length),
              icon: Icons.shopping_bag_rounded,
              tone: Tone.warning,
              caption: 'per transaksi',
            ),
          ],
        ),
        const SizedBox(height: 10),
        _NetProfitCard(
            grossProfit: profit, period: period, estimate: unknownCost > 0),
        if (unknownCost > 0) ...[
          const SizedBox(height: 10),
          const InfoBanner(
            icon: Icons.info_outline_rounded,
            tone: Tone.info,
            message:
                'Laba dihitung modal 0 untuk barang yang harga modalnya belum diisi. Lengkapi di menu Produk.',
          ),
        ],
        const SizedBox(height: 16),
        _PaymentBreakdown(sales: sales, revenue: revenue),
        const SizedBox(height: 16),
        _SalesChart(sales: sales, period: period),
        const SizedBox(height: 16),
        _TopProducts(sales: sales),
      ],
    );
  }
}

class _NetProfitCard extends StatelessWidget {
  final double grossProfit;
  final _Period period;

  /// Some sales lack harga modal, so the figure is not final.
  final bool estimate;

  const _NetProfitCard(
      {required this.grossProfit,
      required this.period,
      required this.estimate});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final expenses = context.select<ExpenseBloc, double>((b) => b.state
        .totalBetween(period.start(now) ?? DateTime(2000),
            now.add(const Duration(days: 1))));
    final net = grossProfit - expenses;
    final positive = net >= 0;
    return AppCard(
      onTap: () => context.push('/expenses'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            IconBox(Icons.savings_rounded,
                tone: positive ? Tone.success : Tone.danger, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Text(estimate ? 'Perkiraan laba bersih' : 'Laba bersih',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: AppColors.body)),
            ),
            Text(AppFormatters.rupiah(net),
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: positive ? AppColors.success : AppColors.danger)),
          ]),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          KeyValueRow('Laba kotor', AppFormatters.rupiah(grossProfit)),
          KeyValueRow('Pengeluaran',
              expenses > 0 ? '-${AppFormatters.rupiah(expenses)}' : 'Rp 0'),
          if (expenses == 0)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Ketuk untuk mencatat pengeluaran toko',
                  style: TextStyle(fontSize: 12, color: AppColors.primary)),
            ),
        ],
      ),
    );
  }
}

class _PaymentBreakdown extends StatelessWidget {
  final List<Transaction> sales;
  final double revenue;

  const _PaymentBreakdown({required this.sales, required this.revenue});

  static const _tones = {
    PaymentMethod.cash: Tone.success,
    PaymentMethod.qris: Tone.primary,
    PaymentMethod.transfer: Tone.info,
    PaymentMethod.kasbon: Tone.warning,
  };

  @override
  Widget build(BuildContext context) {
    final byMethod = <PaymentMethod, double>{};
    for (final t in sales) {
      byMethod[t.paymentMethod] =
          (byMethod[t.paymentMethod] ?? 0) + t.totalAmount;
    }
    final entries = byMethod.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Metode pembayaran',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 10,
              child: Row(children: [
                for (final e in entries)
                  Expanded(
                    flex: (e.value / revenue * 1000).round().clamp(1, 1000),
                    child: ColoredBox(color: _tones[e.key]!.color),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                      color: _tones[e.key]!.color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(e.key.label,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, color: AppColors.ink)),
                ),
                Text('${(e.value / revenue * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(color: AppColors.muted)),
                const SizedBox(width: 12),
                Text(AppFormatters.rupiah(e.value),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.ink)),
              ]),
            ),
        ],
      ),
    );
  }
}

class _SalesChart extends StatelessWidget {
  final List<Transaction> sales;
  final _Period period;

  const _SalesChart({required this.sales, required this.period});

  @override
  Widget build(BuildContext context) {
    final (title, values, labelOf) = _series();
    final maxY = values.fold(0.0, (a, b) => a > b ? a : b);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          SizedBox(
            height: 170,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY == 0 ? 1 : maxY * 1.2,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY == 0 ? 1 : maxY * 1.2 / 4,
                  getDrawingHorizontalLine: (_) =>
                      const FlLine(color: AppColors.border, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      interval: maxY == 0 ? 1 : maxY * 1.2 / 4,
                      getTitlesWidget: (v, meta) => v == meta.max
                          ? const SizedBox.shrink()
                          : Text(
                              AppFormatters.rupiahCompact(v)
                                  .replaceFirst('Rp ', ''),
                              style: const TextStyle(
                                  fontSize: 10, color: AppColors.muted)),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      getTitlesWidget: (v, _) => Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(labelOf(v.toInt()),
                            style: const TextStyle(
                                fontSize: 10, color: AppColors.muted)),
                      ),
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.ink,
                    getTooltipItem: (_, __, rod, ___) => BarTooltipItem(
                      AppFormatters.rupiah(rod.toY),
                      const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < values.length; i++)
                    BarChartGroupData(x: i, barRods: [
                      BarChartRodData(
                        toY: values[i],
                        width: values.length > 20 ? 6 : 14,
                        color: values[i] > 0
                            ? AppColors.primary
                            : AppColors.border,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4)),
                      ),
                    ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  (String, List<double>, String Function(int)) _series() {
    final now = DateTime.now();
    switch (period) {
      case _Period.today:
        final hours = List<double>.filled(24, 0);
        for (final t in sales) {
          hours[t.createdAt.hour] += t.totalAmount;
        }
        final first = hours.indexWhere((v) => v > 0).clamp(0, 23);
        final last = hours.lastIndexWhere((v) => v > 0).clamp(first, 23);
        final from = (first - 1).clamp(0, 23);
        final to = (last + 1).clamp(from, 23);
        final slice = hours.sublist(from, to + 1);
        return (
          'Penjualan per jam',
          slice,
          (i) => slice.length <= 8 || i % 2 == 0 ? '${from + i}' : '',
        );
      case _Period.week:
        final days = List<double>.filled(7, 0);
        final today = DateTime(now.year, now.month, now.day);
        for (final t in sales) {
          final d =
              DateTime(t.createdAt.year, t.createdAt.month, t.createdAt.day);
          final idx = 6 - today.difference(d).inDays;
          if (idx >= 0 && idx < 7) days[idx] += t.totalAmount;
        }
        return (
          'Penjualan 7 hari terakhir',
          days,
          (i) => DateFormat('E', 'id_ID')
              .format(today.subtract(Duration(days: 6 - i))),
        );
      case _Period.month:
        final n = DateTime(now.year, now.month + 1, 0).day;
        final days = List<double>.filled(n, 0);
        for (final t in sales) {
          days[t.createdAt.day - 1] += t.totalAmount;
        }
        return (
          'Penjualan harian ${DateFormat('MMMM', 'id_ID').format(now)}',
          days,
          (i) => (i + 1) % 5 == 1 ? '${i + 1}' : '',
        );
      case _Period.all:
        final monthly = <String, double>{};
        for (final t in sales) {
          final k = DateFormat('yyyy-MM').format(t.createdAt);
          monthly[k] = (monthly[k] ?? 0) + t.totalAmount;
        }
        final keys = monthly.keys.toList()..sort();
        final recent = keys.length > 12 ? keys.sublist(keys.length - 12) : keys;
        return (
          'Penjualan per bulan',
          [for (final k in recent) monthly[k]!],
          (i) => DateFormat('MMM', 'id_ID')
              .format(DateTime.parse('${recent[i]}-01')),
        );
    }
  }
}

class _TopProducts extends StatelessWidget {
  final List<Transaction> sales;

  const _TopProducts({required this.sales});

  @override
  Widget build(BuildContext context) {
    final qty = <String, int>{};
    final revenue = <String, double>{};
    for (final t in sales) {
      for (final i in t.items) {
        qty[i.productName] = (qty[i.productName] ?? 0) + i.quantity;
        revenue[i.productName] = (revenue[i.productName] ?? 0) + i.total;
      }
    }
    final top = qty.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (top.isEmpty) return const SizedBox.shrink();
    final maxQty = top.first.value;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Produk terlaris',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          const Text('Berdasarkan jumlah terjual',
              style: TextStyle(fontSize: 12, color: AppColors.muted)),
          const SizedBox(height: 12),
          for (final (rank, e) in top.take(5).indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: rank == 0
                          ? const Color(0xFFFDE68A)
                          : AppColors.background,
                      shape: BoxShape.circle,
                    ),
                    child: Text('${rank + 1}',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text(e.key,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink)),
                          ),
                          Text('${e.value} pcs',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink)),
                        ]),
                        const SizedBox(height: 6),
                        Row(children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: e.value / maxQty,
                                minHeight: 6,
                                backgroundColor: AppColors.background,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(AppFormatters.rupiahCompact(revenue[e.key]!),
                              style: const TextStyle(
                                  fontSize: 12, color: AppColors.muted)),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ── Riwayat transaksi ───────────────────────────────────────────────────────

class _HistoryView extends StatelessWidget {
  final List<Transaction> transactions;

  const _HistoryView({required this.transactions});

  @override
  Widget build(BuildContext context) {
    if (transactions.isEmpty) {
      return const EmptyState(
        icon: Icons.receipt_long_rounded,
        title: 'Belum ada transaksi',
        message: 'Transaksi di periode ini akan tampil di sini.',
      );
    }

    final groups = <String, List<Transaction>>{};
    for (final t in transactions) {
      groups.putIfAbsent(AppFormatters.dayLabel(t.createdAt), () => []).add(t);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Row(children: [
              Expanded(
                child: Text(entry.key,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted)),
              ),
              Text(
                  AppFormatters.rupiah(entry.value
                      .where((t) => !t.isVoided)
                      .fold(0.0, (s, t) => s + t.totalAmount)),
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted)),
            ]),
          ),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, t) in entry.value.indexed) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  _TxRow(tx: t),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _TxRow extends StatelessWidget {
  final Transaction tx;

  const _TxRow({required this.tx});

  @override
  Widget build(BuildContext context) {
    final icon = switch (tx.paymentMethod) {
      PaymentMethod.cash => Icons.payments_rounded,
      PaymentMethod.qris => Icons.qr_code_2_rounded,
      PaymentMethod.transfer => Icons.account_balance_rounded,
      PaymentMethod.kasbon => Icons.menu_book_rounded,
    };
    return InkWell(
      onTap: () => context.push('/transaction', extra: tx),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            IconBox(icon,
                tone: tx.isVoided ? Tone.neutral : Tone.primary, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      tx.invoiceNumber.isEmpty ? 'Transaksi' : tx.invoiceNumber,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: AppColors.ink)),
                  const SizedBox(height: 2),
                  Text(
                      '${AppFormatters.time(tx.createdAt)} · ${tx.itemCount} barang · ${tx.paymentMethod.label}'
                      '${tx.customerName.isNotEmpty ? ' · ${tx.customerName}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(AppFormatters.rupiah(tx.totalAmount),
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: tx.isVoided ? AppColors.muted : AppColors.ink,
                        decoration:
                            tx.isVoided ? TextDecoration.lineThrough : null)),
                if (tx.isVoided) ...[
                  const SizedBox(height: 3),
                  const StatusBadge('Dibatalkan', tone: Tone.danger),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
