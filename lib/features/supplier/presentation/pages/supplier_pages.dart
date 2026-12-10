import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../purchase/domain/entities/purchase.dart';
import '../../../purchase/presentation/bloc/purchase_bloc.dart';
import '../../domain/entities/supplier.dart';
import '../bloc/supplier_bloc.dart';

List<Purchase> _purchasesOf(BuildContext context, String supplierId) => context
    .watch<PurchaseBloc>()
    .state
    .purchases
    .where((p) => p.supplierId == supplierId)
    .toList();

class SupplierListPage extends StatefulWidget {
  const SupplierListPage({super.key});

  @override
  State<SupplierListPage> createState() => _SupplierListPageState();
}

class _SupplierListPageState extends State<SupplierListPage> {
  bool _showInactive = false;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SupplierBloc>().state;
    final purchases = context.watch<PurchaseBloc>().state.purchases;
    final inactive = state.suppliers.where((s) => !s.active).length;
    final q = _query.toLowerCase();
    final shown = state.suppliers
        .where((s) => _showInactive || s.active)
        .where((s) => q.isEmpty || s.name.toLowerCase().contains(q))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Supplier')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => showSupplierForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Supplier'),
      ),
      body: state.suppliers.isEmpty
          ? const EmptyState(
              icon: Icons.local_shipping_outlined,
              title: 'Belum ada supplier',
              message:
                  'Tambah supplier di sini, atau ketik nama supplier saat mencatat barang masuk.',
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                if (state.suppliers.length > 8)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: const InputDecoration(
                        hintText: 'Cari supplier',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                  ),
                if (inactive > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FilterChip(
                        label: Text('Tampilkan nonaktif ($inactive)'),
                        selected: _showInactive,
                        onSelected: (v) => setState(() => _showInactive = v),
                      ),
                    ),
                  ),
                ColoredBox(
                  color: AppColors.surface,
                  child: Column(children: [
                    for (final (i, s) in shown.indexed) ...[
                      if (i > 0) const Divider(indent: 16),
                      _SupplierRow(
                        supplier: s,
                        purchases: purchases.where((p) => p.supplierId == s.id),
                      ),
                    ],
                  ]),
                ),
              ],
            ),
    );
  }
}

class _SupplierRow extends StatelessWidget {
  final Supplier supplier;
  final Iterable<Purchase> purchases;

  const _SupplierRow({required this.supplier, required this.purchases});

  @override
  Widget build(BuildContext context) {
    final s = supplier;
    final total = purchases.fold(0.0, (a, p) => a + p.total);
    return InkWell(
      onTap: () => context.push('/suppliers/detail', extra: s.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: s.active ? AppColors.ink : AppColors.muted)),
                Text(
                    [
                      if (!s.active) 'Nonaktif',
                      if (s.phone.isNotEmpty) s.phone,
                      '${purchases.length} kali belanja',
                    ].join(' · '),
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(AppFormatters.rupiah(total),
              style: const TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.ink)),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ]),
      ),
    );
  }
}

class SupplierDetailPage extends StatelessWidget {
  final String supplierId;

  const SupplierDetailPage({super.key, required this.supplierId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SupplierBloc>().state.byId(supplierId);
    if (s == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Supplier')),
        body: const EmptyState(
            icon: Icons.local_shipping_outlined,
            title: 'Supplier tidak ditemukan',
            message: 'Data supplier ini sudah tidak ada.'),
      );
    }
    final purchases = _purchasesOf(context, s.id)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final total = purchases.fold(0.0, (a, p) => a + p.total);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.name),
        actions: [
          IconButton(
            tooltip: 'Ubah supplier',
            onPressed: () => showSupplierForm(context, existing: s),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!s.active)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Text('Nonaktif',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.muted)),
                    ),
                  KeyValueRow('Telepon', s.phone.isEmpty ? '-' : s.phone),
                  KeyValueRow('Alamat', s.address.isEmpty ? '-' : s.address),
                  if (s.note.isNotEmpty) KeyValueRow('Catatan', s.note),
                  const Divider(),
                  KeyValueRow('Total belanja', AppFormatters.rupiah(total),
                      emphasize: true),
                ],
              ),
            ),
          ),
          SectionTitle('Riwayat barang masuk (${purchases.length})',
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8)),
          if (purchases.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Belum ada barang masuk dari supplier ini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted)),
            )
          else
            ColoredBox(
              color: AppColors.surface,
              child: Column(children: [
                for (final (i, p) in purchases.indexed) ...[
                  if (i > 0) const Divider(indent: 16),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(AppFormatters.dateTime(p.createdAt),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink)),
                            Text(
                                '${p.items.length} produk · ${p.itemCount} pcs',
                                style: const TextStyle(
                                    fontSize: 12.5, color: AppColors.muted)),
                          ],
                        ),
                      ),
                      Text(AppFormatters.rupiah(p.total),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ],
              ]),
            ),
        ],
      ),
    );
  }
}

Future<void> showSupplierForm(BuildContext context, {Supplier? existing}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => BlocProvider.value(
      value: context.read<SupplierBloc>(),
      child: _SupplierForm(existing: existing),
    ),
  );
}

class _SupplierForm extends StatefulWidget {
  final Supplier? existing;
  const _SupplierForm({this.existing});

  @override
  State<_SupplierForm> createState() => _SupplierFormState();
}

class _SupplierFormState extends State<_SupplierForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  late final _address = TextEditingController(text: widget.existing?.address);
  late final _note = TextEditingController(text: widget.existing?.note);
  late bool _active = widget.existing?.active ?? true;
  late final String _id = widget.existing?.id ?? 'sup-${const Uuid().v4()}';

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final base = widget.existing ??
        Supplier(id: _id, name: '', createdAt: DateTime.now());
    context.read<SupplierBloc>().add(SaveSupplier(base.copyWith(
        name: _name.text,
        phone: _phone.text,
        address: _address.text,
        note: _note.text,
        active: _active)));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SupplierBloc, SupplierState>(
      listener: (context, state) {
        if (state.savedId == _id) {
          Navigator.pop(context);
        } else if (state.error != null) {
          showAppSnack(context, state.error!, tone: Tone.danger);
        }
      },
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.existing == null ? 'Supplier baru' : 'Ubah supplier',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                autofocus: widget.existing == null,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nama supplier'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration:
                    const InputDecoration(labelText: 'No. telepon (opsional)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _address,
                decoration:
                    const InputDecoration(labelText: 'Alamat (opsional)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _note,
                decoration:
                    const InputDecoration(labelText: 'Catatan (opsional)'),
              ),
              if (widget.existing != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aktif'),
                  subtitle: const Text(
                      'Supplier nonaktif tidak muncul saat mencatat barang masuk'),
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _save, child: const Text('Simpan')),
            ],
          ),
        ),
      ),
    );
  }
}
