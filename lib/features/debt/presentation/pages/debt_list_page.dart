import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/debt.dart';
import '../bloc/debt_bloc.dart';
import '../widgets/debt_sheets.dart';

enum _Filter { open, paid, all }

class DebtListPage extends StatefulWidget {
  const DebtListPage({super.key});

  @override
  State<DebtListPage> createState() => _DebtListPageState();
}

class _DebtListPageState extends State<DebtListPage> {
  _Filter _filter = _Filter.open;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kasbon')),
      // Empty state has its own call-to-action; show the FAB only once there is data.
      floatingActionButton:
          context.select<DebtBloc, bool>((b) => b.state.debts.isNotEmpty)
              ? FloatingActionButton.extended(
                  heroTag: null,
                  onPressed: () => showAddDebtSheet(context),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Catat Kasbon'),
                )
              : null,
      body: BlocConsumer<DebtBloc, DebtState>(
        listenWhen: (p, c) => c.message != null && p.message != c.message,
        listener: (context, state) => showAppSnack(context, state.message!,
            tone:
                state.status == DebtStatus.error ? Tone.danger : Tone.success),
        builder: (context, state) {
          final customers = state.customers;
          if (customers.isEmpty) {
            return EmptyState(
              icon: Icons.menu_book_rounded,
              title: 'Belum ada kasbon',
              message:
                  'Catat pelanggan yang belanja dulu bayar belakangan. Bisa juga lewat metode bayar "Kasbon" di kasir.',
              action: FilledButton.icon(
                onPressed: () => showAddDebtSheet(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Catat Kasbon'),
              ),
            );
          }

          final open = customers.where((c) => !c.isPaid).toList();
          final q = _query.toLowerCase();
          final shown = customers.where((c) {
            if (_filter == _Filter.open && c.isPaid) return false;
            if (_filter == _Filter.paid && !c.isPaid) return false;
            return q.isEmpty || c.name.toLowerCase().contains(q);
          }).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Total kasbon belum dibayar',
                        style: TextStyle(fontSize: 13, color: AppColors.muted)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(AppFormatters.rupiah(state.totalRemaining),
                          style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 26,
                              fontWeight: FontWeight.w800)),
                    ),
                    Text('${open.length} pelanggan belum lunas',
                        style: const TextStyle(
                            fontSize: 12.5, color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (customers.length > 5) ...[
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Cari pelanggan',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 4),
              ],
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  children: [
                    for (final (f, label) in [
                      (_Filter.open, 'Belum lunas (${open.length})'),
                      (
                        _Filter.paid,
                        'Lunas (${customers.length - open.length})'
                      ),
                      (_Filter.all, 'Semua'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _filter == f,
                          onSelected: (_) => setState(() => _filter = f),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              if (shown.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 32),
                  child: EmptyState(
                    icon: Icons.celebration_rounded,
                    title: 'Tidak ada data',
                    message: 'Tidak ada pelanggan di filter ini.',
                  ),
                )
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (final (i, c) in shown.indexed) ...[
                      if (i > 0) const Divider(indent: 16),
                      _CustomerRow(customer: c),
                    ],
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CustomerRow extends StatelessWidget {
  final CustomerDebt customer;

  const _CustomerRow({required this.customer});

  @override
  Widget build(BuildContext context) {
    final c = customer;
    final last = c.lastPayment;
    return InkWell(
      onTap: () =>
          context.push('/kasbon/customer?name=${Uri.encodeComponent(c.name)}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink)),
                  const SizedBox(height: 2),
                  Text(
                      last == null
                          ? 'Belum ada pembayaran'
                          : 'Bayar terakhir ${AppFormatters.dayLabel(last.paidAt).toLowerCase()} · ${AppFormatters.rupiah(last.amount).replaceAll(' ', '\u00A0')}',
                      maxLines: 2,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            c.isPaid
                ? const Text('Lunas',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.success))
                : Text(AppFormatters.rupiah(c.remaining),
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink)),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
