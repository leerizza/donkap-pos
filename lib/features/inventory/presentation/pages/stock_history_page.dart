import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../product/domain/entities/product.dart';
import '../../data/stock_ledger.dart';
import '../../domain/entities/stock_movement.dart';

/// Every recorded stock change of one product, newest first.
class StockHistoryPage extends StatelessWidget {
  final Product product;

  const StockHistoryPage({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final movements = StockLedger.forProduct(product.id);
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat stok')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
                Text(
                    product.trackStock
                        ? 'Stok sekarang ${product.qtyWithUnit(product.stock)}'
                        : 'Stok tidak dihitung',
                    style: const TextStyle(color: AppColors.muted)),
              ],
            ),
          ),
          if (movements.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: EmptyState(
                icon: Icons.history_rounded,
                title: 'Belum ada riwayat',
                message:
                    'Riwayat tercatat mulai dari saldo awal atau perubahan stok pertama.',
              ),
            )
          else
            ColoredBox(
              color: AppColors.surface,
              child: Column(children: [
                for (final (i, m) in movements.indexed) ...[
                  if (i > 0) const Divider(indent: 16),
                  _MovementRow(m, product),
                ],
              ]),
            ),
        ],
      ),
    );
  }
}

class _MovementRow extends StatelessWidget {
  final StockMovement m;
  final Product product;

  const _MovementRow(this.m, this.product);

  @override
  Widget build(BuildContext context) {
    final up = m.delta > 0;
    final deltaText = m.type == StockMovementType.opening
        ? product.qtyText(m.resultingStock)
        : '${up ? '+' : '−'}${product.qtyText(m.delta.abs())}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.type.label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, color: AppColors.ink)),
                Text(
                    [
                      AppFormatters.dateTime(m.createdAt),
                      if (m.reason.isNotEmpty) m.reason,
                    ].join(' · '),
                    style:
                        const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(deltaText,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: m.type == StockMovementType.opening
                          ? AppColors.ink
                          : up
                              ? AppColors.success
                              : AppColors.danger)),
              Text(
                  '${product.qtyText(m.previousStock)} → '
                  '${product.qtyText(m.resultingStock)}',
                  style:
                      const TextStyle(fontSize: 11.5, color: AppColors.muted)),
            ],
          ),
        ],
      ),
    );
  }
}
