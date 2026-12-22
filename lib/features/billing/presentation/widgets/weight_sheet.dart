import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../product/domain/entities/product.dart';

/// Asks how much of a weight product to sell. Returns grams, or null when
/// cancelled. A quick weight button returns at once; a typed weight or
/// rupiah amount is confirmed with the button.
Future<int?> showWeightSheet(BuildContext context, Product product,
    {int? current}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => WeightSheet(product: product, current: current),
  );
}

class WeightSheet extends StatefulWidget {
  final Product product;
  final int? current;

  const WeightSheet({super.key, required this.product, this.current});

  static const quickWeights = [250, 500, 750, 1000, 2000];

  static String quickLabel(int grams) => switch (grams) {
        250 => '¼ kg',
        500 => '½ kg',
        750 => '¾ kg',
        _ => AppFormatters.kg(grams),
      };

  @override
  State<WeightSheet> createState() => _WeightSheetState();
}

class _WeightSheetState extends State<WeightSheet> {
  bool _byAmount = false;
  late final _ctrl = TextEditingController(
      text: widget.current == null
          ? ''
          : AppFormatters.kgNumber(widget.current!));

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Product get _p => widget.product;

  int? get _grams {
    if (_byAmount) {
      final g = _p.gramsForAmount(AppFormatters.parseMoney(_ctrl.text));
      return g > 0 ? g : null;
    }
    return AppFormatters.parseKg(_ctrl.text);
  }

  void _setMode(bool byAmount) {
    final g = _grams;
    setState(() {
      _byAmount = byAmount;
      _ctrl.text = g == null
          ? ''
          : byAmount
              ? AppFormatters.number(_p.lineTotal(g))
              : AppFormatters.kgNumber(g);
    });
  }

  @override
  Widget build(BuildContext context) {
    final grams = _grams;
    final editing = widget.current != null;
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_p.name,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(
                '${AppFormatters.rupiah(_p.price)}/kg'
                '${_p.trackStock ? ' · Stok ${_p.qtyText(_p.stock)}' : ''}',
                style: const TextStyle(fontSize: 13, color: AppColors.muted)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final g in WeightSheet.quickWeights)
                ActionChip(
                  label: Text(
                      '${WeightSheet.quickLabel(g)} · '
                      '${AppFormatters.rupiah(_p.lineTotal(g))}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  onPressed: () => Navigator.pop(context, g),
                ),
            ]),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                    value: false,
                    label: Text('Berat (kg)'),
                    icon: Icon(Icons.scale_rounded)),
                ButtonSegment(
                    value: true,
                    label: Text('Harga (Rp)'),
                    icon: Icon(Icons.payments_outlined)),
              ],
              selected: {_byAmount},
              onSelectionChanged: (s) => _setMode(s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              key: ValueKey(_byAmount),
              controller: _ctrl,
              autofocus: true,
              keyboardType: _byAmount
                  ? TextInputType.number
                  : const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: _byAmount
                  ? [ThousandsInputFormatter()]
                  : [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,/]'))],
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                hintText: _byAmount ? '10.000' : '0,25',
                prefixText: _byAmount ? 'Rp ' : null,
                suffixText: _byAmount ? null : 'kg',
                helperText: _byAmount
                    ? 'Pembeli minta "10 ribu": ketik jumlah uangnya'
                    : 'Contoh: 0,25 · 1,5 · 1/4',
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (grams != null) Navigator.pop(context, grams);
              },
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(children: [
                Expanded(
                  child: Text(
                      grams == null
                          ? 'Isi berat atau harga'
                          : _p.qtyText(grams),
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                if (grams != null)
                  Text(AppFormatters.rupiah(_p.lineTotal(grams)),
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDark)),
              ]),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed:
                  grams == null ? null : () => Navigator.pop(context, grams),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              icon: const Icon(Icons.check_rounded),
              label: Text(editing ? 'Simpan' : 'Masukkan ke keranjang'),
            ),
          ],
        ),
      ),
    );
  }
}
