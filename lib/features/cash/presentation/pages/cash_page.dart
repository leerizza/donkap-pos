import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../debt/presentation/bloc/debt_bloc.dart';
import '../../../expense/presentation/bloc/expense_bloc.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../transaction/presentation/bloc/transaction_bloc.dart';
import '../../domain/cash_session.dart';
import '../bloc/cash_bloc.dart';

CashSummary liveSummary(BuildContext context, CashSession s) {
  final tx = context.watch<TransactionBloc>().state;
  return CashSummary.compute(
    session: s,
    end: DateTime.now().add(const Duration(seconds: 1)),
    transactions: tx is TransactionLoaded ? tx.transactions : const [],
    debts: context.watch<DebtBloc>().state.debts,
    expenses: context.watch<ExpenseBloc>().state.expenses,
  );
}

String _signed(double v) => v == 0 ? 'Rp 0' : '−${AppFormatters.rupiah(v)}';

/// Kas harian: open the drawer, record cash in/out, close with a count.
class CashPage extends StatelessWidget {
  const CashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<CashBloc, CashState>(
      listenWhen: (p, c) => c.error != null && p.error != c.error,
      listener: (context, s) =>
          showAppSnack(context, s.error!, tone: Tone.danger),
      child: BlocBuilder<CashBloc, CashState>(
        builder: (context, state) {
          final open = state.open;
          return Scaffold(
            appBar: AppBar(title: const Text('Kas harian')),
            body: open == null
                ? _ClosedView(state: state)
                : _OpenView(session: open),
            bottomNavigationBar: open == null
                ? null
                : BottomActionBar(
                    child: FilledButton(
                      onPressed: () => _closeSheet(context, open),
                      child: const Text('Tutup kasir'),
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class _ClosedView extends StatefulWidget {
  final CashState state;
  const _ClosedView({required this.state});

  @override
  State<_ClosedView> createState() => _ClosedViewState();
}

class _ClosedViewState extends State<_ClosedView> {
  final _opening = TextEditingController();

  @override
  void dispose() {
    _opening.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final history = widget.state.sessions.where((s) => !s.isOpen).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Buka kasir',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text(
                  'Hitung uang di laci sebelum mulai berjualan. Saat tutup, aplikasi menghitung uang yang seharusnya ada.',
                  style: TextStyle(fontSize: 13, color: AppColors.muted)),
              const SizedBox(height: 12),
              TextField(
                controller: _opening,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsInputFormatter()],
                decoration: const InputDecoration(
                    labelText: 'Saldo awal (uang di laci)', prefixText: 'Rp '),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: widget.state.busy
                    ? null
                    : () => context.read<CashBloc>().add(
                        OpenShift(AppFormatters.parseMoney(_opening.text))),
                child: const Text('Buka kasir'),
              ),
            ],
          ),
        ),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 20),
          const SectionTitle('Riwayat tutup kasir'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final (i, s) in history.take(30).indexed) ...[
                if (i > 0) const Divider(indent: 16),
                _HistoryRow(s),
              ],
            ]),
          ),
        ],
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final CashSession s;
  const _HistoryRow(this.s);

  @override
  Widget build(BuildContext context) {
    final diff = s.difference ?? 0;
    return InkWell(
      onTap: () => context.push('/cash/session', extra: s.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppFormatters.dateTime(s.openedAt),
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, color: AppColors.ink)),
                Text('Uang di laci ${AppFormatters.rupiah(s.countedCash ?? 0)}',
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.muted)),
              ],
            ),
          ),
          Text(
              diff == 0
                  ? 'Pas'
                  : '${diff > 0 ? '+' : '−'}${AppFormatters.rupiah(diff.abs())}',
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: diff == 0
                      ? AppColors.success
                      : diff > 0
                          ? AppColors.info
                          : AppColors.danger)),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ]),
      ),
    );
  }
}

class _OpenView extends StatelessWidget {
  final CashSession session;
  const _OpenView({required this.session});

  @override
  Widget build(BuildContext context) {
    final sum = liveSummary(context, session);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Text(
              'Kasir dibuka ${AppFormatters.dateTime(session.openedAt)}',
              style: const TextStyle(color: AppColors.muted)),
        ),
        SummaryCard(summary: sum),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _entrySheet(context, isIn: true),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Kas masuk'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _entrySheet(context, isIn: false),
              icon: const Icon(Icons.remove_rounded),
              label: const Text('Kas keluar'),
            ),
          ),
        ]),
        if (session.entries.isNotEmpty) ...[
          const SizedBox(height: 20),
          const SectionTitle('Kas masuk & keluar manual'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final (i, e) in session.entries.reversed.indexed) ...[
                if (i > 0) const Divider(indent: 16),
                ListTile(
                  title: Text(e.note.isEmpty
                      ? (e.isIn ? 'Kas masuk' : 'Kas keluar')
                      : e.note),
                  subtitle: Text(AppFormatters.time(e.at)),
                  trailing: Text(
                      '${e.isIn ? '+' : '−'}${AppFormatters.rupiah(e.amount)}',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color:
                              e.isIn ? AppColors.success : AppColors.danger)),
                ),
              ],
            ]),
          ),
        ],
      ],
    );
  }
}

class SummaryCard extends StatelessWidget {
  final CashSummary summary;
  final double? counted;

  const SummaryCard({super.key, required this.summary, this.counted});

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final diff = counted == null ? null : counted! - s.expected;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KeyValueRow('Saldo awal', AppFormatters.rupiah(s.openingBalance)),
          KeyValueRow('Penjualan tunai', AppFormatters.rupiah(s.cashSales)),
          KeyValueRow(
              'Pembayaran kasbon', AppFormatters.rupiah(s.kasbonPayments)),
          KeyValueRow('Kas masuk', AppFormatters.rupiah(s.cashIn)),
          KeyValueRow('Pengembalian (batal jual)', _signed(s.refunds)),
          KeyValueRow('Kas keluar', _signed(s.cashOut)),
          KeyValueRow('Pengeluaran tunai', _signed(s.cashExpenses)),
          const Divider(),
          KeyValueRow('Saldo kas seharusnya', AppFormatters.rupiah(s.expected),
              emphasize: true),
          if (counted != null) ...[
            KeyValueRow('Saldo kas aktual', AppFormatters.rupiah(counted!)),
            KeyValueRow(
                'Selisih',
                diff == 0
                    ? 'Pas'
                    : '${diff! > 0 ? '+' : '−'}${AppFormatters.rupiah(diff.abs())}',
                valueColor: diff == 0
                    ? AppColors.success
                    : diff! > 0
                        ? AppColors.info
                        : AppColors.danger),
          ],
          if (s.nonCashSales > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                  'QRIS & transfer ${AppFormatters.rupiah(s.nonCashSales)} tidak masuk laci.',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ),
        ],
      ),
    );
  }
}

Future<void> _entrySheet(BuildContext context, {required bool isIn}) async {
  final amount = TextEditingController();
  final note = TextEditingController();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(isIn ? 'Kas masuk' : 'Kas keluar',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(
              controller: amount,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsInputFormatter()],
              decoration:
                  const InputDecoration(labelText: 'Jumlah', prefixText: 'Rp '),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: note,
              decoration: InputDecoration(
                  labelText: 'Keterangan',
                  hintText:
                      isIn ? 'cth. Tambah uang kecil' : 'cth. Setor ke bank'),
            ),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Simpan')),
          ],
        ),
      ),
    ),
  );
  if (ok == true && context.mounted) {
    context.read<CashBloc>().add(AddCashEntry(CashEntry(
          id: const Uuid().v4(),
          isIn: isIn,
          amount: AppFormatters.parseMoney(amount.text),
          note: note.text.trim(),
          at: DateTime.now(),
        )));
  }
}

Future<void> _closeSheet(BuildContext context, CashSession session) async {
  final summary = CashSummary.compute(
    session: session,
    end: DateTime.now().add(const Duration(seconds: 1)),
    transactions: switch (context.read<TransactionBloc>().state) {
      TransactionLoaded s => s.transactions,
      _ => const [],
    },
    debts: context.read<DebtBloc>().state.debts,
    expenses: context.read<ExpenseBloc>().state.expenses,
  );
  final counted = TextEditingController();
  final note = TextEditingController();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
      final value = AppFormatters.parseMoney(counted.text);
      final diff = value - summary.expected;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Tutup kasir',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              KeyValueRow('Saldo kas seharusnya',
                  AppFormatters.rupiah(summary.expected),
                  emphasize: true),
              const SizedBox(height: 8),
              TextField(
                controller: counted,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsInputFormatter()],
                onChanged: (_) => setLocal(() {}),
                decoration: const InputDecoration(
                    labelText: 'Uang di laci (hasil hitung)',
                    prefixText: 'Rp '),
              ),
              const SizedBox(height: 8),
              if (counted.text.isNotEmpty)
                Text(
                    diff == 0
                        ? 'Pas, tidak ada selisih'
                        : diff > 0
                            ? 'Lebih ${AppFormatters.rupiah(diff)}'
                            : 'Kurang ${AppFormatters.rupiah(-diff)}',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: diff == 0
                            ? AppColors.success
                            : diff > 0
                                ? AppColors.info
                                : AppColors.danger)),
              const SizedBox(height: 10),
              TextField(
                controller: note,
                decoration:
                    const InputDecoration(labelText: 'Catatan (opsional)'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: counted.text.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, true),
                child: const Text('Tutup kasir'),
              ),
            ],
          ),
        ),
      );
    }),
  );
  if (ok == true && context.mounted) {
    context.read<CashBloc>().add(CloseShift(
        AppFormatters.parseMoney(counted.text), summary, note.text.trim()));
    context.push('/cash/session', extra: session.id);
  }
}

/// Text for WhatsApp etc.
String closingText(CashSession s, String shopName) {
  final sum = s.closedSummary!;
  final diff = s.difference ?? 0;
  String line(String label, String v) => '$label: $v';
  return [
    'Tutup kasir${shopName.isEmpty ? '' : ' $shopName'}',
    '${AppFormatters.dateTime(s.openedAt)} s/d ${AppFormatters.dateTime(s.closedAt!)}',
    '',
    line('Saldo awal', AppFormatters.rupiah(sum.openingBalance)),
    line('Penjualan tunai', AppFormatters.rupiah(sum.cashSales)),
    line('Pembayaran kasbon', AppFormatters.rupiah(sum.kasbonPayments)),
    line('Kas masuk', AppFormatters.rupiah(sum.cashIn)),
    line('Pengembalian', _signed(sum.refunds)),
    line('Kas keluar', _signed(sum.cashOut)),
    line('Pengeluaran tunai', _signed(sum.cashExpenses)),
    line('Saldo kas seharusnya', AppFormatters.rupiah(sum.expected)),
    line('Saldo kas aktual', AppFormatters.rupiah(s.countedCash ?? 0)),
    line(
        'Selisih',
        diff == 0
            ? 'pas'
            : '${diff > 0 ? '+' : '−'}${AppFormatters.rupiah(diff.abs())}'),
    if (sum.nonCashSales > 0)
      'QRIS & transfer (tidak di laci): ${AppFormatters.rupiah(sum.nonCashSales)}',
    if (s.closingNote.isNotEmpty) 'Catatan: ${s.closingNote}',
  ].join('\n');
}

class CashSessionPage extends StatelessWidget {
  final String sessionId;
  const CashSessionPage({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context) {
    final s = context
        .watch<CashBloc>()
        .state
        .sessions
        .where((x) => x.id == sessionId)
        .firstOrNull;
    final shop = context.read<ShopBloc>().state;
    final shopName = shop is ShopLoaded ? shop.shop.name : '';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tutup kasir'),
        actions: [
          if (s != null && !s.isOpen)
            IconButton(
              tooltip: 'Bagikan',
              onPressed: () => Share.share(closingText(s, shopName)),
              icon: const Icon(Icons.share_outlined),
            ),
        ],
      ),
      body: s == null || s.isOpen || s.closedSummary == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Text(
                      '${AppFormatters.dateTime(s.openedAt)} s/d ${AppFormatters.dateTime(s.closedAt!)}',
                      style: const TextStyle(color: AppColors.muted)),
                ),
                SummaryCard(summary: s.closedSummary!, counted: s.countedCash),
                if (s.closingNote.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('Catatan: ${s.closingNote}'),
                  ),
              ],
            ),
    );
  }
}
