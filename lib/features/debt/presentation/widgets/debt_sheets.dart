import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../domain/entities/debt.dart';
import '../bloc/debt_bloc.dart';

/// Form to record a manual kasbon. Pre-fills [customerName] when opened
/// from a customer's page.
Future<void> showAddDebtSheet(BuildContext context, {String? customerName}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AddDebtSheet(customerName: customerName),
  );
}

/// Records a payment for [customer]. Returns when the sheet closes.
Future<void> showPayDebtSheet(BuildContext context, CustomerDebt customer) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PayDebtSheet(customer: customer),
  );
}

class _SheetFrame extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Widget action;

  const _SheetFrame(
      {required this.title, required this.children, required this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            ...children,
            const SizedBox(height: 20),
            action,
          ],
        ),
      ),
    );
  }
}

class _AddDebtSheet extends StatefulWidget {
  final String? customerName;

  const _AddDebtSheet({this.customerName});

  @override
  State<_AddDebtSheet> createState() => _AddDebtSheetState();
}

class _AddDebtSheetState extends State<_AddDebtSheet> {
  late final _name = TextEditingController(text: widget.customerName);
  final _phone = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    for (final c in [_name, _phone, _amount, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty && AppFormatters.parseMoney(_amount.text) > 0;

  void _save() {
    context.read<DebtBloc>().add(AddDebt(Debt(
          id: const Uuid().v4(),
          customerName: _name.text.trim(),
          phone: _phone.text.trim(),
          amount: AppFormatters.parseMoney(_amount.text),
          note: _note.text.trim(),
          createdAt: DateTime.now(),
        )));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final names = context
        .read<DebtBloc>()
        .state
        .customers
        .map((c) => c.name)
        .toList();
    final fixedName = widget.customerName != null;
    return _SheetFrame(
      title: fixedName ? 'Kasbon baru · ${widget.customerName}' : 'Catat kasbon',
      action: FilledButton.icon(
        onPressed: _valid ? _save : null,
        icon: const Icon(Icons.check_rounded),
        label: const Text('Simpan Kasbon'),
      ),
      children: [
        if (!fixedName) ...[
          Autocomplete<String>(
            optionsBuilder: (v) {
              final q = v.text.trim().toLowerCase();
              if (q.isEmpty) return const Iterable.empty();
              return names.where((n) => n.toLowerCase().contains(q));
            },
            onSelected: (n) => setState(() => _name.text = n),
            fieldViewBuilder: (context, ctrl, focus, _) => TextField(
              controller: ctrl,
              focusNode: focus,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama pelanggan',
                prefixIcon: Icon(Icons.person_rounded),
              ),
              onChanged: (v) => setState(() => _name.text = v),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'No. HP (opsional)',
              prefixIcon: Icon(Icons.phone_rounded),
            ),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _amount,
          autofocus: fixedName,
          keyboardType: TextInputType.number,
          inputFormatters: [ThousandsInputFormatter()],
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          decoration:
              const InputDecoration(labelText: 'Jumlah', prefixText: 'Rp '),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          decoration: const InputDecoration(
            labelText: 'Catatan (opsional)',
            hintText: 'cth. beras 5kg, gas',
            prefixIcon: Icon(Icons.notes_rounded),
          ),
        ),
      ],
    );
  }
}

class _PayDebtSheet extends StatefulWidget {
  final CustomerDebt customer;

  const _PayDebtSheet({required this.customer});

  @override
  State<_PayDebtSheet> createState() => _PayDebtSheetState();
}

class _PayDebtSheetState extends State<_PayDebtSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  double get _value => AppFormatters.parseMoney(_amount.text);

  @override
  Widget build(BuildContext context) {
    final remaining = widget.customer.remaining;
    final over = _value > remaining;
    return _SheetFrame(
      title: 'Terima pembayaran',
      action: FilledButton.icon(
        onPressed: _value > 0 && !over
            ? () {
                context.read<DebtBloc>().add(PayCustomerDebt(
                    widget.customer.name, _value,
                    note: _note.text.trim()));
                Navigator.pop(context);
              }
            : null,
        icon: const Icon(Icons.check_rounded),
        label: Text(_value >= remaining && _value > 0
            ? 'Lunasi Kasbon'
            : 'Simpan Pembayaran'),
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.dangerSoft,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(children: [
            Expanded(
              child: Text('Sisa kasbon ${widget.customer.name}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, color: AppColors.danger)),
            ),
            Text(AppFormatters.rupiah(remaining),
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.danger)),
          ]),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _amount,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [ThousandsInputFormatter()],
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
            labelText: 'Jumlah dibayar',
            prefixText: 'Rp ',
            errorText: over ? 'Melebihi sisa kasbon' : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [
          ActionChip(
            label: Text('Lunas · ${AppFormatters.rupiah(remaining)}'),
            onPressed: () => setState(
                () => _amount.text = AppFormatters.number(remaining)),
          ),
          if (remaining >= 20000)
            ActionChip(
              label: Text(
                  'Separuh · ${AppFormatters.rupiah((remaining / 2).roundToDouble())}'),
              onPressed: () => setState(() => _amount.text =
                  AppFormatters.number((remaining / 2).roundToDouble())),
            ),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          decoration: const InputDecoration(
            labelText: 'Catatan (opsional)',
            prefixIcon: Icon(Icons.notes_rounded),
          ),
        ),
      ],
    );
  }
}
