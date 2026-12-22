import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/import/product_import_service.dart';
import '../../domain/product_import.dart';
import '../bloc/product_bloc.dart';

/// Import products from .xlsx: pick → preview → explicit confirm → summary.
class ProductImportPage extends StatefulWidget {
  final ProductImportService service;
  const ProductImportPage({super.key, required this.service});

  @override
  State<ProductImportPage> createState() => _ProductImportPageState();
}

class _ProductImportPageState extends State<ProductImportPage> {
  final _operationId = 'import-${const Uuid().v4()}';
  List<List<String>>? _table;
  String _fileName = '';
  bool _updateExisting = false;
  bool _busy = false;
  ImportPlan? _plan;
  int? _saved;

  void _rebuildPlan() {
    final table = _table;
    if (table == null) return;
    _plan = ImportPlan.build(table, context.read<ProductBloc>().state.products,
        updateExisting: _updateExisting,
        // Keep new ids stable across toggles so a retry cannot duplicate.
        newId: _idFor);
  }

  final _ids = <int, String>{};
  int _idCursor = 0;
  String _idFor() => _ids.putIfAbsent(_idCursor++, () => const Uuid().v4());

  Future<void> _pick() async {
    // Custom extension filters throw on Android 6 for unknown MIME types.
    final FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(type: FileType.any);
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'Pemilih file tidak bisa dibuka: $e',
            tone: Tone.danger);
      }
      return;
    }
    final path = result?.files.single.path;
    if (path == null || !mounted) return;
    if (!path.toLowerCase().endsWith('.xlsx')) {
      showAppSnack(context, 'Pilih file Excel berakhiran .xlsx',
          tone: Tone.warning);
      return;
    }
    setState(() => _busy = true);
    try {
      final table =
          ProductImportService.readTable(await File(path).readAsBytes());
      setState(() {
        _table = table;
        _fileName = result!.files.single.name;
        _idCursor = 0;
        _ids.clear();
        _rebuildPlan();
      });
    } on FormatException catch (e) {
      if (mounted) showAppSnack(context, e.message, tone: Tone.danger);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _commit() async {
    final plan = _plan!;
    final ok = await showConfirmDialog(
      context,
      title: 'Impor ${plan.toSave.length} produk?',
      message: [
        if (plan.count(ImportAction.create) > 0)
          '${plan.count(ImportAction.create)} produk baru',
        if (plan.count(ImportAction.update) > 0)
          '${plan.count(ImportAction.update)} produk yang sudah ada diperbarui',
        if (plan.count(ImportAction.invalid) > 0)
          '${plan.count(ImportAction.invalid)} baris bermasalah tidak diimpor',
      ].join('\n'),
      confirmLabel: 'Impor',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final r = await widget.service.commit(plan, _operationId);
    if (!mounted) return;
    setState(() => _busy = false);
    r.fold(
      (f) => showAppSnack(context, f.message, tone: Tone.danger),
      (n) {
        context.read<ProductBloc>().add(LoadProducts());
        setState(() => _saved = n);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    return Scaffold(
      appBar: AppBar(title: const Text('Impor produk dari Excel')),
      body: _saved != null
          ? _Done(plan: plan!, saved: _saved!)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                          'Kolom: Nama Barang, Barcode, Kategori, Harga Modal, Harga Jual, Stok, Satuan, Harga Grosir, Minimal Grosir. '
                          'Wajib diisi: Nama Barang dan Harga Jual.',
                          style:
                              TextStyle(fontSize: 13, color: AppColors.muted)),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: ProductImportService.shareTemplate,
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('Ambil template Excel'),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: _busy ? null : _pick,
                        icon: const Icon(Icons.upload_file_rounded),
                        label: Text(_table == null
                            ? 'Pilih file .xlsx'
                            : 'Pilih file lain'),
                      ),
                      if (_fileName.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(_fileName,
                              style: const TextStyle(color: AppColors.muted)),
                        ),
                    ],
                  ),
                ),
                if (plan != null) ..._preview(plan),
              ],
            ),
      bottomNavigationBar: _saved == null && plan != null
          ? BottomActionBar(
              child: FilledButton(
                onPressed: _busy || plan.toSave.isEmpty ? null : _commit,
                child: Text(plan.toSave.isEmpty
                    ? 'Tidak ada yang diimpor'
                    : 'Impor ${plan.toSave.length} produk'),
              ),
            )
          : null,
    );
  }

  List<Widget> _preview(ImportPlan plan) {
    if (plan.missingColumns.isNotEmpty) {
      return [
        const SizedBox(height: 12),
        InfoBanner(
            icon: Icons.error_outline_rounded,
            tone: Tone.danger,
            message:
                'Kolom wajib tidak ditemukan: ${plan.missingColumns.join(', ')}. '
                'Pakai template, judul kolom ada di baris pertama.'),
      ];
    }
    final problems =
        plan.rows.where((r) => r.action == ImportAction.invalid).toList();
    final updates = plan.rows
        .where((r) =>
            r.action == ImportAction.update || r.action == ImportAction.skip)
        .length;
    return [
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _Count('Baru', plan.count(ImportAction.create), AppColors.success),
        _Count('Diperbarui', plan.count(ImportAction.update), AppColors.info),
        _Count('Dilewati', plan.count(ImportAction.skip), AppColors.muted),
        _Count('Bermasalah', problems.length, AppColors.danger),
      ]),
      if (plan.unknownColumns.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Kolom diabaikan: ${plan.unknownColumns.join(', ')}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
        ),
      if (updates > 0)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Perbarui produk yang sudah ada'),
          subtitle: Text(
              '$updates baris cocok dengan produk yang sudah ada (barcode atau nama). '
              'Bila mati, baris itu dilewati.'),
          value: _updateExisting,
          onChanged: (v) => setState(() {
            _updateExisting = v;
            _idCursor = 0;
            _rebuildPlan();
          }),
        ),
      if (problems.isNotEmpty) ...[
        const SizedBox(height: 12),
        SectionTitle('Baris bermasalah (${problems.length})'),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final (i, r) in problems.take(100).indexed) ...[
              if (i > 0) const Divider(indent: 16),
              ListTile(
                dense: true,
                title:
                    Text('Baris ${r.line}: ${r.name.isEmpty ? '-' : r.name}'),
                subtitle: Text(r.errors.join('\n'),
                    style: const TextStyle(color: AppColors.danger)),
              ),
            ],
          ]),
        ),
      ],
      if (plan.toSave.isNotEmpty) ...[
        const SizedBox(height: 12),
        SectionTitle('Akan disimpan (${plan.toSave.length})'),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final (i, r) in plan.toSave.take(100).indexed) ...[
              if (i > 0) const Divider(indent: 16),
              ListTile(
                dense: true,
                title: Text(r.result!.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text([
                  r.action == ImportAction.create ? 'Baru' : 'Diperbarui',
                  AppFormatters.rupiah(r.result!.price),
                  r.result!.trackStock
                      ? 'stok ${r.result!.qtyWithUnit(r.result!.stock)}'
                      : 'stok tidak dihitung',
                ].join(' · ')),
              ),
            ],
            if (plan.toSave.length > 100)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text('dan ${plan.toSave.length - 100} lainnya',
                    style: const TextStyle(color: AppColors.muted)),
              ),
          ]),
        ),
      ],
    ];
  }
}

class _Count extends StatelessWidget {
  final String label;
  final int n;
  final Color color;
  const _Count(this.label, this.n, this.color);

  @override
  Widget build(BuildContext context) => Chip(
        label: Text('$label $n',
            style: TextStyle(fontWeight: FontWeight.w700, color: color)),
      );
}

class _Done extends StatelessWidget {
  final ImportPlan plan;
  final int saved;
  const _Done({required this.plan, required this.saved});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('$saved produk tersimpan',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              KeyValueRow('Produk baru', '${plan.count(ImportAction.create)}'),
              KeyValueRow('Diperbarui', '${plan.count(ImportAction.update)}'),
              KeyValueRow(
                  'Dilewati (sudah ada)', '${plan.count(ImportAction.skip)}'),
              KeyValueRow('Bermasalah, tidak diimpor',
                  '${plan.count(ImportAction.invalid)}'),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () => context.pop(), child: const Text('Selesai')),
            ],
          ),
        ),
      ],
    );
  }
}
