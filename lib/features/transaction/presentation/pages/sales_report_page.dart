import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/utils/export_service.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../debt/domain/entities/debt.dart';
import '../../../debt/presentation/bloc/debt_bloc.dart';
import '../../../expense/presentation/bloc/expense_bloc.dart';
import '../../domain/report_summary.dart';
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
    try {
      if (format == 'xlsx') {
        await service.exportExcel(sales, _period.label);
      } else {
        await service.exportPdf(sales, _period.label);
      }
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'Ekspor gagal: $e', tone: Tone.danger);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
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
                      _SummaryView(transactions: all, period: _period),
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
  final List<Transaction> transactions;
  final _Period period;

  const _SummaryView({required this.transactions, required this.period});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final start = period.start(now);
    final end = DateTime(now.year, now.month, now.day + 1);
    final expenses = context.select<ExpenseBloc, double>(
        (b) => b.state.totalBetween(start ?? DateTime(2000), end));
    final debts = context.select<DebtBloc, List<Debt>>((b) => b.state.debts);
    final summary = ReportSummary.compute(
      transactions: transactions,
      debts: debts,
      expenses: expenses,
      start: start,
      end: end,
    );
    final sales = transactions
        .where((t) =>
            !t.isVoided && (start == null || !t.createdAt.isBefore(start)))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        _ProfitCard(summary: summary),
        const SizedBox(height: 12),
        _CashInCard(summary: summary),
        const SizedBox(height: 12),
        AppCard(
          onTap: () => context.go('/kasbon'),
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kasbon belum dibayar',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: AppColors.ink)),
                  Text('Semua pelanggan, saat ini',
                      style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ),
            ),
            Text(AppFormatters.rupiah(summary.kasbonOutstanding),
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: summary.kasbonOutstanding > 0
                        ? AppColors.warning
                        : AppColors.ink)),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ]),
        ),
        if (sales.isNotEmpty) ...[
          const SizedBox(height: 12),
          _SalesChart(sales: sales, period: period),
          const SizedBox(height: 12),
          _TopProducts(sales: sales),
        ],
      ],
    );
  }
}

class _ProfitCard extends StatelessWidget {
  final ReportSummary summary;

  const _ProfitCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final op = s.operatingProfit;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Penjualan',
              style: TextStyle(fontSize: 13, color: AppColors.muted)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(AppFormatters.rupiah(s.sales),
                style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    letterSpacing: -0.3)),
          ),
          Text('${s.transactionCount} transaksi · ${s.itemsSold} barang',
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
          const SizedBox(height: 10),
          const Divider(),
          const SizedBox(height: 6),
          KeyValueRow(s.isEstimate ? 'Perkiraan laba kotor' : 'Laba kotor',
              AppFormatters.rupiah(s.grossProfit)),
          InkWell(
            onTap: () => context.push('/expenses'),
            child: KeyValueRow(
                'Pengeluaran',
                s.expenses > 0
                    ? '−${AppFormatters.rupiah(s.expenses)}'
                    : 'Rp 0'),
          ),
          const SizedBox(height: 6),
          const Divider(),
          const SizedBox(height: 6),
          KeyValueRow('Estimasi laba operasional', AppFormatters.rupiah(op),
              emphasize: true,
              valueColor: op < 0 ? AppColors.danger : AppColors.ink),
          if (s.isEstimate)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                  '${s.salesWithUnknownCost} transaksi berisi barang tanpa harga modal (dihitung Rp 0). Lengkapi di menu Produk.',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ),
          if (s.expenses == 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: InkWell(
                onTap: () => context.push('/expenses'),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Catat pengeluaran toko (listrik, gaji, sewa)',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CashInCard extends StatelessWidget {
  final ReportSummary summary;

  const _CashInCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final s = summary;
    String money(PaymentMethod m) =>
        AppFormatters.rupiah(s.paidSalesByMethod[m] ?? 0);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KeyValueRow('Kas masuk', AppFormatters.rupiah(s.cashIn),
              emphasize: true),
          const SizedBox(height: 4),
          KeyValueRow('Penjualan tunai', money(PaymentMethod.cash)),
          KeyValueRow('Penjualan QRIS', money(PaymentMethod.qris)),
          KeyValueRow('Penjualan transfer', money(PaymentMethod.transfer)),
          KeyValueRow(
              'Pelunasan kasbon', AppFormatters.rupiah(s.kasbonRepayments)),
          if (s.kasbonSales > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                  'Penjualan kasbon ${AppFormatters.rupiah(s.kasbonSales)} belum dihitung sebagai kas.',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted)),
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
    // Ranked by pieces (a weighed line counts once); weight products show
    // the kilos sold.
    final qty = <String, int>{};
    final grams = <String, int>{};
    final revenue = <String, double>{};
    for (final t in sales) {
      for (final i in t.items) {
        qty[i.productName] = (qty[i.productName] ?? 0) + i.pieces;
        if (i.byWeight) {
          grams[i.productName] = (grams[i.productName] ?? 0) + i.quantity;
        }
        revenue[i.productName] = (revenue[i.productName] ?? 0) + i.total;
      }
    }
    final top = qty.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (top.isEmpty) return const SizedBox.shrink();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Produk terlaris',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final (rank, e) in top.take(5).indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    child: Text('${rank + 1}.',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.muted)),
                  ),
                  Expanded(
                    child: Text(e.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, color: AppColors.ink)),
                  ),
                  const SizedBox(width: 8),
                  Text(
                      grams.containsKey(e.key)
                          ? AppFormatters.kg(grams[e.key]!)
                          : '${e.value} pcs',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: AppColors.ink)),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 84,
                    child: Text(AppFormatters.rupiah(revenue[e.key]!),
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            fontSize: 12.5, color: AppColors.muted)),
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
