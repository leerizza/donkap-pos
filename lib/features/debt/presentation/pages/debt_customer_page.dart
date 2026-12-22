import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../domain/entities/debt.dart';
import '../bloc/debt_bloc.dart';
import '../widgets/debt_sheets.dart';

class DebtCustomerPage extends StatelessWidget {
  final String customerName;

  const DebtCustomerPage({super.key, required this.customerName});

  void _remind(BuildContext context, CustomerDebt c) {
    final shopState = context.read<ShopBloc>().state;
    final shop = shopState is ShopLoaded && shopState.shop.name.isNotEmpty
        ? shopState.shop.name
        : 'toko kami';
    Share.share(
        'Halo ${c.name}, ini pengingat dari $shop. '
        'Sisa kasbon Anda saat ini ${AppFormatters.rupiah(c.remaining)}. '
        'Terima kasih 🙏',
        subject: 'Pengingat kasbon');
  }

  Future<void> _cancelDebt(BuildContext context, Debt d) async {
    if (d.payments.isNotEmpty) {
      showAppSnack(context, 'Kasbon yang sudah dicicil tidak bisa dibatalkan.',
          tone: Tone.warning);
      return;
    }
    final ok = await showConfirmDialog(context,
        title: 'Batalkan catatan kasbon?',
        message:
            'Kasbon ${AppFormatters.rupiah(d.amount)} (${AppFormatters.date(d.createdAt)}) tidak lagi ditagih. Catatannya tetap tersimpan di riwayat.',
        confirmLabel: 'Batalkan',
        destructive: true);
    if (ok && context.mounted) context.read<DebtBloc>().add(CancelDebt(d.id));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DebtBloc, DebtState>(
      builder: (context, state) {
        final key = CustomerDebt.keyOf(customerName);
        final c = state.customers
            .where((c) => CustomerDebt.keyOf(c.name) == key)
            .firstOrNull;

        if (c == null) {
          return Scaffold(
            appBar: AppBar(title: Text(customerName)),
            body: const EmptyState(
              icon: Icons.menu_book_rounded,
              title: 'Tidak ada kasbon',
              message: 'Catatan kasbon pelanggan ini sudah dihapus.',
            ),
          );
        }

        final events = <({DateTime at, Widget row})>[
          for (final d in c.debts) ...[
            (
              at: d.createdAt,
              row: _EventRow(
                icon: Icons.shopping_bag_rounded,
                tone: Tone.warning,
                title: d.note.isEmpty ? 'Kasbon' : d.note,
                when: d.createdAt,
                amount: '+${AppFormatters.rupiah(d.amount)}',
                amountColor: AppColors.danger,
                onLongPress: d.transactionId.isEmpty && !d.isCancelled
                    ? () => _cancelDebt(context, d)
                    : null,
              ),
            ),
            for (final p in d.payments)
              (
                at: p.paidAt,
                row: _EventRow(
                  icon: Icons.payments_rounded,
                  tone: Tone.success,
                  title: p.note.isEmpty ? 'Pembayaran' : p.note,
                  when: p.paidAt,
                  amount: '-${AppFormatters.rupiah(p.amount)}',
                  amountColor: AppColors.success,
                ),
              ),
            if (d.isCancelled)
              (
                at: d.cancelledAt!,
                row: _EventRow(
                  icon: Icons.block_rounded,
                  tone: Tone.neutral,
                  title: d.transactionId.isEmpty
                      ? 'Kasbon dibatalkan'
                      : 'Transaksi dibatalkan, sisa kasbon dihapus',
                  when: d.cancelledAt!,
                  amount:
                      '-${AppFormatters.rupiah((d.amount - d.paid).clamp(0, double.infinity))}',
                  amountColor: AppColors.muted,
                ),
              ),
          ],
        ]..sort((a, b) => b.at.compareTo(a.at));

        return Scaffold(
          appBar: AppBar(
            title: Text(c.name),
            actions: [
              IconButton(
                tooltip: 'Kasbon baru',
                onPressed: () =>
                    showAddDebtSheet(context, customerName: c.name),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(c.isPaid ? 'Semua kasbon lunas' : 'Sisa kasbon',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.muted)),
                      const Spacer(),
                      if (c.phone.isNotEmpty)
                        Row(children: [
                          const Icon(Icons.phone_rounded,
                              size: 14, color: AppColors.muted),
                          const SizedBox(width: 4),
                          Text(c.phone,
                              style: const TextStyle(
                                  fontSize: 12.5, color: AppColors.muted)),
                        ]),
                    ]),
                    const SizedBox(height: 4),
                    Text(AppFormatters.rupiah(c.remaining),
                        style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: c.isPaid
                                ? AppColors.success
                                : AppColors.danger)),
                    if (c.total > 0) ...[
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: LinearProgressIndicator(
                          value: (c.total - c.remaining) / c.total,
                          minHeight: 8,
                          color: AppColors.success,
                          backgroundColor: AppColors.dangerSoft,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                          'Dibayar ${AppFormatters.rupiah(c.total - c.remaining)} dari ${AppFormatters.rupiah(c.total)}',
                          style: const TextStyle(
                              fontSize: 12.5, color: AppColors.muted)),
                    ],
                  ],
                ),
              ),
              if (!c.isPaid) ...[
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _remind(context, c),
                      style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8)),
                      child:
                          const Text('Ingatkan', maxLines: 1, softWrap: false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: () => showPayDebtSheet(context, c),
                      icon: const Icon(Icons.payments_rounded),
                      label: const Text('Terima Bayaran'),
                    ),
                  ),
                ]),
              ],
              const SizedBox(height: 20),
              const SectionTitle('Riwayat',
                  subtitle: 'Tekan lama kasbon manual untuk menghapus'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final (i, e) in events.indexed) ...[
                    if (i > 0) const Divider(indent: 64),
                    e.row,
                  ],
                ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EventRow extends StatelessWidget {
  final IconData icon;
  final Tone tone;
  final String title;
  final DateTime when;
  final String amount;
  final Color amountColor;
  final VoidCallback? onLongPress;

  const _EventRow({
    required this.icon,
    required this.tone,
    required this.title,
    required this.when,
    required this.amount,
    required this.amountColor,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          IconBox(icon, tone: tone, size: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.ink)),
                Text(AppFormatters.dateTime(when),
                    style:
                        const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          Text(amount,
              style:
                  TextStyle(fontWeight: FontWeight.w800, color: amountColor)),
        ]),
      ),
    );
  }
}
