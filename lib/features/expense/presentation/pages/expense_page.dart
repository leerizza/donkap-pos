import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/expense.dart';
import '../../../cash/presentation/bloc/cash_bloc.dart';
import '../bloc/expense_bloc.dart';

IconData expenseIcon(String category) => switch (category) {
      'Listrik & Air' => Icons.bolt_rounded,
      'Gaji' => Icons.badge_rounded,
      'Sewa' => Icons.storefront_rounded,
      'Transportasi' => Icons.two_wheeler_rounded,
      'Plastik & Perlengkapan' => Icons.shopping_bag_rounded,
      _ => Icons.receipt_long_rounded,
    };

Future<void> showExpenseSheet(BuildContext context, {Expense? expense}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => BlocProvider.value(
      value: context.read<ExpenseBloc>(),
      child: _ExpenseSheet(expense: expense),
    ),
  );
}

class ExpensePage extends StatelessWidget {
  const ExpensePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ExpenseBloc, ExpenseState>(
      listenWhen: (a, b) =>
          a.seq != b.seq && (b.message != null || b.error != null),
      listener: (context, state) => state.error != null
          ? showAppSnack(context, state.error!, tone: Tone.danger)
          : showAppSnack(context, state.message!, tone: Tone.success),
      builder: (context, state) {
        final now = DateTime.now();
        final monthStart = DateTime(now.year, now.month);
        final monthTotal =
            state.totalBetween(monthStart, DateTime(now.year, now.month + 1));
        final byDay = <DateTime, List<Expense>>{};
        for (final e in state.expenses) {
          byDay
              .putIfAbsent(
                  DateTime(e.date.year, e.date.month, e.date.day), () => [])
              .add(e);
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Pengeluaran')),
          floatingActionButton: state.expenses.isEmpty
              ? null
              : FloatingActionButton.extended(
                  heroTag: null,
                  onPressed: () => showExpenseSheet(context),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Catat'),
                ),
          body: state.expenses.isEmpty
              ? EmptyState(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Belum ada pengeluaran',
                  message:
                      'Catat biaya toko seperti listrik, gaji, atau sewa supaya estimasi laba operasional di laporan akurat.',
                  action: FilledButton.icon(
                    onPressed: () => showExpenseSheet(context),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Catat pengeluaran'),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    StatTile(
                      label: 'Pengeluaran bulan ini',
                      value: AppFormatters.rupiah(monthTotal),
                      icon: Icons.account_balance_wallet_rounded,
                      tone: Tone.danger,
                    ),
                    for (final entry in byDay.entries) ...[
                      const SizedBox(height: 16),
                      SectionTitle(AppFormatters.dayLabel(entry.key),
                          trailing: Text(
                              AppFormatters.rupiah(entry.value
                                  .fold(0.0, (s, e) => s + e.amount)),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.muted))),
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: Column(children: [
                          for (final (i, e) in entry.value.indexed) ...[
                            if (i > 0) const Divider(indent: 16, endIndent: 16),
                            ListTile(
                              onTap: () =>
                                  showExpenseSheet(context, expense: e),
                              leading: IconBox(expenseIcon(e.category),
                                  tone: Tone.danger, size: 36),
                              title: Text(e.category,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              subtitle: e.note.isEmpty ? null : Text(e.note),
                              trailing: Text(
                                  '-${AppFormatters.rupiah(e.amount)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.danger)),
                            ),
                          ],
                        ]),
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class _ExpenseSheet extends StatefulWidget {
  final Expense? expense;
  const _ExpenseSheet({this.expense});

  @override
  State<_ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends State<_ExpenseSheet> {
  late String _category = widget.expense?.category ?? Expense.categories.first;
  late final _amount = TextEditingController(
      text: widget.expense == null
          ? ''
          : AppFormatters.number(widget.expense!.amount));
  late final _note = TextEditingController(text: widget.expense?.note ?? '');
  late DateTime _date = widget.expense?.date ?? DateTime.now();
  late final String? _openShift = context.read<CashBloc>().state.open?.id;
  bool _fromDrawer = true;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (d != null) {
      setState(() =>
          _date = DateTime(d.year, d.month, d.day, _date.hour, _date.minute));
    }
  }

  void _save() {
    context.read<ExpenseBloc>().add(SaveExpense(Expense(
          id: widget.expense?.id ?? const Uuid().v4(),
          category: _category,
          amount: AppFormatters.parseMoney(_amount.text),
          note: _note.text.trim(),
          date: _date,
          cashSessionId: widget.expense?.cashSessionId ??
              (_fromDrawer ? _openShift ?? '' : ''),
        )));
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Hapus pengeluaran?',
      message: '$_category ${AppFormatters.rupiah(widget.expense!.amount)}',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok || !mounted) return;
    context.read<ExpenseBloc>().add(DeleteExpense(widget.expense!.id));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final amount = AppFormatters.parseMoney(_amount.text);
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Text(
                    widget.expense == null
                        ? 'Catat pengeluaran'
                        : 'Ubah pengeluaran',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              if (widget.expense != null)
                IconButton(
                  tooltip: 'Hapus',
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: AppColors.danger),
                ),
            ]),
            const SizedBox(height: 14),
            const FieldLabel('Jenis'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in Expense.categories)
                ChoiceChip(
                  avatar: Icon(expenseIcon(c), size: 18),
                  label: Text(c),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ]),
            const SizedBox(height: 16),
            const FieldLabel('Jumlah'),
            TextField(
              controller: _amount,
              autofocus: widget.expense == null,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsInputFormatter()],
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              decoration:
                  const InputDecoration(hintText: '0', prefixText: 'Rp '),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.event_rounded),
              label: Text('Tanggal: ${AppFormatters.date(_date)}'),
            ),
            if (widget.expense == null && _openShift != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Diambil dari uang laci kasir'),
                subtitle: const Text('Mengurangi saldo kas saat tutup kasir'),
                value: _fromDrawer,
                onChanged: (v) => setState(() => _fromDrawer = v),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: amount > 0 ? _save : null,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}
