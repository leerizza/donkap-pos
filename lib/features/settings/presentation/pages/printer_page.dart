import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../bloc/printer_bloc.dart';
import '../bloc/printer_event.dart';
import '../bloc/printer_state.dart';

class PrinterPage extends StatefulWidget {
  const PrinterPage({super.key});

  @override
  State<PrinterPage> createState() => _PrinterPageState();
}

class _PrinterPageState extends State<PrinterPage> {
  @override
  void initState() {
    super.initState();
    context.read<PrinterBloc>().add(ScanPrintersEvent());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Printer Struk')),
      body: BlocConsumer<PrinterBloc, PrinterState>(
        listenWhen: (p, c) =>
            (c.errorMessage != null && c.errorMessage != p.errorMessage) ||
            (c.status == PrinterStatus.connected &&
                p.status == PrinterStatus.connecting),
        listener: (context, state) {
          if (state.errorMessage != null) {
            showAppSnack(context, state.errorMessage!, tone: Tone.danger);
          } else {
            showAppSnack(context, 'Printer terhubung', tone: Tone.success);
          }
        },
        builder: (context, state) {
          final busy = state.status == PrinterStatus.scanning ||
              state.status == PrinterStatus.connecting;
          final hasPrinter = state.connectedMac != null;
          return RefreshIndicator(
            onRefresh: () async =>
                context.read<PrinterBloc>().add(ScanPrintersEvent()),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        IconBox(Icons.print_rounded,
                            tone: hasPrinter ? Tone.success : Tone.neutral,
                            size: 48),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  hasPrinter
                                      ? (state.connectedName ?? 'Printer')
                                      : 'Belum ada printer',
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 2),
                              Text(
                                  hasPrinter
                                      ? state.connectedMac!
                                      : 'Pilih printer dari daftar di bawah',
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.muted)),
                            ],
                          ),
                        ),
                        if (hasPrinter)
                          const StatusBadge('Tersimpan',
                              tone: Tone.success, icon: Icons.check_rounded),
                      ]),
                      if (hasPrinter) ...[
                        const SizedBox(height: 14),
                        Row(children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => context
                                  .read<PrinterBloc>()
                                  .add(DisconnectPrinterEvent()),
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                  minimumSize: const Size(0, 46)),
                              icon: const Icon(Icons.link_off_rounded),
                              label: const Text('Lepas'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: state.status ==
                                      PrinterStatus.testPrinting
                                  ? null
                                  : () {
                                      final s = context.read<ShopBloc>().state;
                                      context.read<PrinterBloc>().add(
                                          TestPrintEvent(s is ShopLoaded &&
                                                  s.shop.name.isNotEmpty
                                              ? s.shop.name
                                              : 'Donkap POS'));
                                    },
                              style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 46)),
                              icon: const Icon(Icons.receipt_rounded),
                              label: const Text('Tes Cetak'),
                            ),
                          ),
                        ]),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SectionTitle(
                  'Perangkat terpasang',
                  subtitle: 'Printer yang sudah di-pair lewat Bluetooth HP',
                  trailing: busy
                      ? const Padding(
                          padding: EdgeInsets.all(8),
                          child: SizedBox(
                              width: 18,
                              height: 18,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : IconButton(
                          tooltip: 'Muat ulang',
                          onPressed: () => context
                              .read<PrinterBloc>()
                              .add(ScanPrintersEvent()),
                          icon: const Icon(Icons.refresh_rounded,
                              color: AppColors.primary),
                        ),
                ),
                if (state.devices.isEmpty && !busy)
                  const AppCard(
                    child: Text(
                        'Belum ada perangkat. Pasangkan printer dulu lewat pengaturan Bluetooth.',
                        style: TextStyle(color: AppColors.muted)),
                  )
                else
                  MenuGroup(children: [
                    for (final d in state.devices)
                      MenuTile(
                        icon: Icons.bluetooth_rounded,
                        tone: d.macAdress == state.connectedMac
                            ? Tone.success
                            : Tone.info,
                        title: d.name.isEmpty ? 'Tanpa nama' : d.name,
                        subtitle: d.macAdress,
                        trailing: d.macAdress == state.connectedMac
                            ? const Icon(Icons.check_circle_rounded,
                                color: AppColors.success)
                            : TextButton(
                                onPressed: busy
                                    ? null
                                    : () => context.read<PrinterBloc>().add(
                                        ConnectPrinterEvent(
                                            mac: d.macAdress, name: d.name)),
                                child: const Text('Pakai'),
                              ),
                      ),
                  ]),
                const SizedBox(height: 20),
                const SectionTitle('Cara menghubungkan printer baru'),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, step) in const [
                        'Nyalakan printer thermal Bluetooth.',
                        'Buka pengaturan Bluetooth HP, lalu pair printer (PIN biasanya 0000 atau 1234).',
                        'Kembali ke sini, tarik ke bawah untuk memuat ulang, lalu ketuk "Pakai".',
                      ].indexed)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 11,
                                backgroundColor: AppColors.primarySoft,
                                child: Text('${i + 1}',
                                    style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primaryDark)),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: Text(step,
                                      style: const TextStyle(height: 1.4))),
                            ],
                          ),
                        ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => AppSettings.openAppSettings(
                            type: AppSettingsType.bluetooth),
                        icon: const Icon(Icons.bluetooth_searching_rounded),
                        label: const Text('Buka Pengaturan Bluetooth'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
