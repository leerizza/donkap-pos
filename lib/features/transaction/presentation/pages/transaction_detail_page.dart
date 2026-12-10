import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../billing/presentation/pages/receipt_page.dart';
import '../../../debt/presentation/bloc/debt_bloc.dart';
import '../../../product/presentation/stock_sync.dart';
import '../../domain/entities/transaction.dart';
import '../bloc/transaction_bloc.dart';

class TransactionDetailPage extends StatelessWidget {
  final Transaction transaction;

  const TransactionDetailPage({super.key, required this.transaction});

  Future<void> _void(BuildContext context, Transaction tx) async {
    final reasons = ['Salah input', 'Pelanggan batal', 'Barang dikembalikan'];
    String? reason = reasons.first;
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Batalkan transaksi?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    'Stok ${tx.itemCount} barang akan dikembalikan dan transaksi tidak dihitung di laporan.'
                    '${tx.paymentMethod == PaymentMethod.kasbon ? ' Catatan kasbon ${tx.customerName} untuk transaksi ini ikut dihapus.' : ''}',
                    style: const TextStyle(height: 1.45)),
                const SizedBox(height: 14),
                const Text('Alasan',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.ink)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in [...reasons, 'Lainnya'])
                    ChoiceChip(
                      label: Text(r),
                      selected: reason == r,
                      onSelected: (_) => setLocal(() => reason = r),
                    ),
                ]),
                if (reason == 'Lainnya') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: ctrl,
                    autofocus: true,
                    decoration:
                        const InputDecoration(hintText: 'Tulis alasan…'),
                  ),
                ],
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          actions: [
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                  child: const Text('Tidak'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      backgroundColor: AppColors.danger),
                  child: const Text('Batalkan'),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;

    final finalReason =
        reason == 'Lainnya' ? (ctrl.text.trim().isEmpty ? 'Lainnya' : ctrl.text.trim()) : reason!;
    applyStockDelta(context, {
      for (final i in tx.items) i.productId: i.quantity,
    });
    context.read<TransactionBloc>().add(VoidTransactionEvent(tx, finalReason));
    if (tx.paymentMethod == PaymentMethod.kasbon) {
      context.read<DebtBloc>().add(RemoveDebtsOfTransaction(tx.id));
    }
    showAppSnack(context, 'Transaksi dibatalkan, stok dikembalikan',
        tone: Tone.success);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TransactionBloc, TransactionState>(
      builder: (context, state) {
        // The loaded list is a List<TransactionModel> at runtime, so look up
        // with firstOrNull instead of firstWhere(orElse: () => Transaction).
        final Transaction tx = (state is TransactionLoaded
                ? state.transactions
                    .where((t) => t.id == transaction.id)
                    .firstOrNull
                : null) ??
            transaction;

        return Scaffold(
          appBar: AppBar(
              title: Text(
                  tx.invoiceNumber.isEmpty ? 'Transaksi' : tx.invoiceNumber)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              if (tx.isVoided) ...[
                InfoBanner(
                  icon: Icons.block_rounded,
                  tone: Tone.danger,
                  message:
                      'Dibatalkan ${AppFormatters.dateTime(tx.voidedAt!)}${tx.voidReason.isNotEmpty ? ' · ${tx.voidReason}' : ''}',
                ),
                const SizedBox(height: 12),
              ],
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(AppFormatters.dateTime(tx.createdAt),
                            style: const TextStyle(
                                fontSize: 13, color: AppColors.muted)),
                      ),
                      StatusBadge(tx.paymentMethod.label, tone: Tone.primary),
                    ]),
                    const SizedBox(height: 8),
                    Text(AppFormatters.rupiah(tx.totalAmount),
                        style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            decoration: tx.isVoided
                                ? TextDecoration.lineThrough
                                : null)),
                    if (tx.customerName.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('Pelanggan: ${tx.customerName}',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${tx.itemCount} barang',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    for (final i in tx.items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 32,
                              child: Text('${i.quantity}×',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.muted)),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(i.productName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.ink)),
                                  Text(AppFormatters.rupiah(i.price),
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.muted)),
                                ],
                              ),
                            ),
                            Text(AppFormatters.rupiah(i.total),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink)),
                          ],
                        ),
                      ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(),
                    ),
                    if (tx.discountAmount > 0) ...[
                      KeyValueRow('Subtotal', AppFormatters.rupiah(tx.subtotal)),
                      KeyValueRow('Diskon',
                          '-${AppFormatters.rupiah(tx.discountAmount)}',
                          valueColor: AppColors.danger),
                    ],
                    KeyValueRow('Total', AppFormatters.rupiah(tx.totalAmount),
                        emphasize: true),
                    if (tx.paymentMethod == PaymentMethod.cash) ...[
                      KeyValueRow('Uang diterima',
                          AppFormatters.rupiah(tx.cashReceived)),
                      KeyValueRow('Kembalian',
                          AppFormatters.rupiah(
                              tx.change.clamp(0, double.infinity))),
                    ],
                    KeyValueRow(
                      tx.hasUnknownCost ? 'Laba kotor*' : 'Laba kotor',
                      AppFormatters.rupiah(tx.profit),
                      valueColor:
                          tx.profit >= 0 ? AppColors.success : AppColors.danger,
                    ),
                    if (tx.hasUnknownCost)
                      const Text('* Sebagian barang belum ada harga modalnya.',
                          style:
                              TextStyle(fontSize: 11.5, color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ReceiptActions(transaction: tx),
              if (!tx.isVoided) ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: () => _void(context, tx),
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      minimumSize: const Size(0, 48)),
                  icon: const Icon(Icons.block_rounded),
                  label: const Text('Batalkan transaksi'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
