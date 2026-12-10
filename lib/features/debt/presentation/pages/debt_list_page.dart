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
      floatingActionButton: context.select<DebtBloc, bool>(
              (b) => b.state.debts.isNotEmpty)
          ? FloatingActionButton.extended(
              onPressed: () => showAddDebtSheet(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Catat Kasbon'),
            )
          : null,
      body: BlocConsumer<DebtBloc, DebtState>(
        listenWhen: (p, c) => c.message != null && p.message != c.message,
        listener: (context, state) => showAppSnack(context, state.message!,
            tone: state.status == DebtStatus.error ? Tone.danger : Tone.success),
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
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Total belum dibayar',
                        style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    FittedBox(
                      child: Text(AppFormatters.rupiah(state.totalRemaining),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(height: 4),
                    Text('${open.length} pelanggan masih punya kasbon',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w600)),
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
                      (_Filter.paid,
                          'Lunas (${customers.length - open.length})'),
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
                      if (i > 0) const Divider(indent: 70),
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
    return InkWell(
      onTap: () => context.push(
          '/kasbon/customer?name=${Uri.encodeComponent(c.name)}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 21,
              backgroundColor:
                  c.isPaid ? AppColors.successSoft : AppColors.warningSoft,
              child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: c.isPaid ? AppColors.success : AppColors.warning)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink)),
                  const SizedBox(height: 2),
                  Text(
                      'Terakhir ${AppFormatters.dayLabel(c.lastActivity).toLowerCase()}',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.muted)),
                ],
              ),
            ),
            c.isPaid
                ? const StatusBadge('Lunas',
                    tone: Tone.success, icon: Icons.check_rounded)
                : Text(AppFormatters.rupiah(c.remaining),
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.danger)),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
