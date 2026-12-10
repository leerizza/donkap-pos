import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/utils/receipt_service.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../transaction/domain/entities/transaction.dart';

/// Shown after a successful checkout.
class ReceiptSuccessView extends StatelessWidget {
  final Transaction transaction;

  const ReceiptSuccessView({super.key, required this.transaction});

  @override
  Widget build(BuildContext context) {
    final tx = transaction;
    final isCash = tx.paymentMethod == PaymentMethod.cash;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
          children: [
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1),
                duration: const Duration(milliseconds: 420),
                curve: Curves.elasticOut,
                builder: (_, v, child) =>
                    Transform.scale(scale: v, child: child),
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: const BoxDecoration(
                      color: AppColors.successSoft, shape: BoxShape.circle),
                  child: const Icon(Icons.check_rounded,
                      size: 52, color: AppColors.success),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
                tx.paymentMethod == PaymentMethod.kasbon
                    ? 'Kasbon dicatat'
                    : 'Pembayaran berhasil',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
                '${tx.invoiceNumber} · ${AppFormatters.dateTime(tx.createdAt)}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.muted)),
            const SizedBox(height: 20),
            if (isCash && tx.change > 0)
              Container(
                padding: const EdgeInsets.all(18),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.successSoft,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Column(children: [
                  const Text('Kembalian',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.success)),
                  const SizedBox(height: 4),
                  FittedBox(
                    child: Text(AppFormatters.rupiah(tx.change),
                        style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            color: AppColors.success)),
                  ),
                ]),
              ),
            AppCard(
              child: Column(children: [
                KeyValueRow('Total', AppFormatters.rupiah(tx.totalAmount),
                    emphasize: true),
                const SizedBox(height: 4),
                KeyValueRow('Metode', tx.paymentMethod.label),
                if (tx.customerName.isNotEmpty)
                  KeyValueRow('Pelanggan', tx.customerName),
                if (isCash)
                  KeyValueRow(
                      'Uang diterima', AppFormatters.rupiah(tx.cashReceived)),
                if (tx.discountAmount > 0)
                  KeyValueRow(
                      'Diskon', '-${AppFormatters.rupiah(tx.discountAmount)}',
                      valueColor: AppColors.danger),
              ]),
            ),
            const SizedBox(height: 16),
            ReceiptActions(transaction: tx),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
          icon: const Icon(Icons.add_shopping_cart_rounded),
          label: const Text('Transaksi Baru'),
        ),
      ),
    );
  }
}

/// Print + share buttons for any saved transaction.
class ReceiptActions extends StatefulWidget {
  final Transaction transaction;

  const ReceiptActions({super.key, required this.transaction});

  @override
  State<ReceiptActions> createState() => _ReceiptActionsState();
}

class _ReceiptActionsState extends State<ReceiptActions> {
  bool _printing = false;

  Shop get _shop {
    final s = context.read<ShopBloc>().state;
    return s is ShopLoaded ? s.shop : const Shop();
  }

  Future<void> _print() async {
    setState(() => _printing = true);
    final error = await ReceiptService.print(widget.transaction, _shop);
    if (!mounted) return;
    setState(() => _printing = false);
    showAppSnack(context, error ?? 'Struk dicetak',
        tone: error == null ? Tone.success : Tone.danger);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _printing ? null : _print,
            icon: _printing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.print_rounded),
            label: Text(_printing ? 'Mencetak…' : 'Cetak'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => ReceiptService.share(widget.transaction, _shop),
            icon: const Icon(Icons.share_rounded),
            label: const Text('Bagikan'),
          ),
        ),
      ],
    );
  }
}
