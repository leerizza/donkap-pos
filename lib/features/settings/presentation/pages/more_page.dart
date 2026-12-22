import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../product/data/catalog/barcode_lookup.dart';
import '../../../expense/presentation/bloc/expense_bloc.dart';
import '../../../purchase/presentation/bloc/purchase_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/service_locator.dart';
import '../../../../core/utils/backup_service.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../debt/presentation/bloc/debt_bloc.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../transaction/presentation/bloc/transaction_bloc.dart';
import '../bloc/printer_bloc.dart';
import '../bloc/printer_state.dart';

class MorePage extends StatefulWidget {
  const MorePage({super.key});

  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<MorePage> {
  final _backup = sl<BackupService>();
  bool _backingUp = false;
  bool _restoring = false;

  Future<void> _export() async {
    setState(() => _backingUp = true);
    try {
      await _backup.exportBackup();
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  Future<void> _import() async {
    final ok = await showConfirmDialog(context,
        title: 'Pulihkan data?',
        message:
            'Semua data di HP ini (produk, transaksi, kasbon, info toko) akan diganti dengan isi file backup. '
            'File diperiksa dulu; jika rusak, data di HP tidak diubah. Salinan data saat ini disimpan otomatis.',
        confirmLabel: 'Pilih file',
        destructive: true);
    if (!ok) return;
    setState(() => _restoring = true);
    String result;
    try {
      result = await _backup.importBackup();
    } catch (e) {
      result = 'Pemulihan gagal: $e';
    }
    if (!mounted) return;
    setState(() => _restoring = false);
    if (result == 'ok') {
      context.read<ProductBloc>().add(LoadProducts());
      context.read<TransactionBloc>().add(const LoadTransactionsEvent());
      context.read<ShopBloc>().add(LoadShopEvent());
      context.read<DebtBloc>().add(LoadDebts());
      context.read<PurchaseBloc>().add(LoadPurchases());
      context.read<ExpenseBloc>().add(LoadExpenses());
      showAppSnack(context, 'Data berhasil dipulihkan', tone: Tone.success);
    } else if (result != 'batal') {
      showAppSnack(context, result, tone: Tone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lastBackup = BackupService.lastBackupAt;
    return Scaffold(
      appBar: AppBar(title: const Text('Lainnya')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          BlocBuilder<ShopBloc, ShopState>(
            builder: (context, state) {
              final shop = state is ShopLoaded ? state.shop : null;
              final name = shop?.name.isNotEmpty == true
                  ? shop!.name
                  : 'Nama toko belum diisi';
              final address = [shop?.addressLine1, shop?.addressLine2]
                  .where((a) => a != null && a.isNotEmpty)
                  .join(', ');
              return AppCard(
                onTap: () => context.push('/shop'),
                child: Row(children: [
                  const Icon(Icons.storefront_rounded,
                      size: 28, color: AppColors.body),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(
                            address.isEmpty
                                ? 'Ketuk untuk melengkapi info toko'
                                : address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12.5, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit_rounded,
                      size: 20, color: AppColors.primary),
                ]),
              );
            },
          ),
          const SizedBox(height: 24),
          const SectionTitle('Toko & perangkat'),
          MenuGroup(children: [
            MenuTile(
              icon: Icons.storefront_rounded,
              title: 'Info toko & QRIS',
              subtitle: 'Nama, alamat, kode QRIS, catatan struk',
              onTap: () => context.push('/shop'),
            ),
            BlocBuilder<PrinterBloc, PrinterState>(
              builder: (context, state) => MenuTile(
                icon: Icons.print_rounded,
                tone: Tone.info,
                title: 'Printer struk',
                subtitle: state.connectedMac == null
                    ? 'Belum diatur'
                    : (state.connectedName ?? 'Printer tersimpan'),
                trailing: state.connectedMac == null
                    ? null
                    : const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(Icons.check_circle_rounded,
                            color: AppColors.success, size: 20),
                      ),
                onTap: () => context.push('/printer'),
              ),
            ),
          ]),
          const SizedBox(height: 24),
          const SectionTitle('Stok & keuangan'),
          MenuGroup(children: [
            MenuTile(
              icon: Icons.local_shipping_rounded,
              tone: Tone.info,
              title: 'Barang masuk',
              subtitle: 'Catat belanja dari supplier, stok bertambah',
              onTap: () => context.push('/purchases'),
            ),
            MenuTile(
              icon: Icons.shopping_cart_checkout_rounded,
              tone: Tone.warning,
              title: 'Saran belanja',
              subtitle: 'Barang habis, paling laku, jarang laku',
              onTap: () => context.push('/restock'),
            ),
            MenuTile(
              icon: Icons.point_of_sale_rounded,
              tone: Tone.success,
              title: 'Kas harian',
              subtitle: 'Buka & tutup kasir, hitung selisih uang laci',
              onTap: () => context.push('/cash'),
            ),
            MenuTile(
              icon: Icons.store_mall_directory_outlined,
              tone: Tone.info,
              title: 'Supplier',
              subtitle: 'Kontak dan riwayat belanja per supplier',
              onTap: () => context.push('/suppliers'),
            ),
            MenuTile(
              icon: Icons.account_balance_wallet_rounded,
              tone: Tone.danger,
              title: 'Pengeluaran',
              subtitle: 'Listrik, gaji, sewa',
              onTap: () => context.push('/expenses'),
            ),
            MenuTile(
              icon: Icons.fact_check_rounded,
              tone: Tone.warning,
              title: 'Stock opname',
              subtitle: 'Koreksi stok barang rusak / hilang',
              onTap: () => context.push('/stock-opname'),
            ),
            MenuTile(
              icon: Icons.upload_file_rounded,
              tone: Tone.info,
              title: 'Impor produk dari Excel',
              subtitle: 'Masukkan banyak barang sekaligus',
              onTap: () => context.push('/products/import'),
            ),
          ]),
          const SizedBox(height: 24),
          SectionTitle(
            'Data & keamanan',
            subtitle: lastBackup == null
                ? 'Belum pernah backup'
                : 'Backup terakhir ${AppFormatters.dayLabel(lastBackup).toLowerCase()}',
          ),
          if (BackupService.restoreIncomplete) ...[
            InfoBanner(
              icon: Icons.warning_amber_rounded,
              tone: Tone.danger,
              message:
                  'Pemulihan data terakhir terputus dan data sebelumnya tidak bisa dikembalikan. Data mungkin tidak lengkap: pulihkan lagi dari file backup.',
              actionLabel: 'Pulihkan',
              onTap: _restoring ? null : _import,
            ),
            const SizedBox(height: 10),
          ],
          if (BackupService.isBackupDue) ...[
            const InfoBanner(
              icon: Icons.shield_outlined,
              tone: Tone.info,
              message:
                  'Semua data hanya tersimpan di HP ini. Backup rutin & simpan di Google Drive / WhatsApp agar aman jika HP rusak.',
            ),
            const SizedBox(height: 10),
          ],
          MenuGroup(children: [
            MenuTile(
              icon: Icons.cloud_upload_rounded,
              tone: Tone.success,
              title: 'Backup data',
              subtitle: 'File tidak dienkripsi. Simpan di tempat aman.',
              trailing: _backingUp ? const _Spinner() : null,
              onTap: _backingUp ? null : _export,
            ),
            MenuTile(
              icon: Icons.settings_backup_restore_rounded,
              tone: Tone.danger,
              title: 'Pulihkan data',
              subtitle: 'Ambil data dari file backup',
              trailing: _restoring ? const _Spinner() : null,
              onTap: _restoring ? null : _import,
            ),
            SwitchListTile(
              secondary: const Icon(Icons.travel_explore_rounded,
                  color: AppColors.body),
              title: const Text('Cari nama produk online',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text(
                  'Saat daftar barcode baru, hanya nomor barcode dikirim ke Open Food Facts'),
              value: BarcodeLookup.enabled,
              onChanged: (v) async {
                await BarcodeLookup.setEnabled(v);
                setState(() {});
              },
            ),
          ]),
          const SizedBox(height: 28),
          Center(
            child: Column(children: [
              Image.asset('assets/images/logo.png',
                  width: 40, height: 40, semanticLabel: 'Logo Donkap POS'),
              const SizedBox(height: 6),
              const Text('Donkap POS · v1.0.0',
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ),
        ],
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(4),
        child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2)),
      );
}
