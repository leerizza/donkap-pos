import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/backup_service.dart';
import 'app_widgets.dart';

/// Shown instead of the app when start-up (opening data, finishing an
/// interrupted operation, migrations) throws. Without it the app would
/// crash on every launch and the shop could not even save its data.
class StartupErrorApp extends StatelessWidget {
  final Object error;
  const StartupErrorApp({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Donkap POS',
      theme: AppTheme.lightTheme,
      debugShowCheckedModeBanner: false,
      home: _StartupErrorPage(error: error),
    );
  }
}

class _StartupErrorPage extends StatefulWidget {
  final Object error;
  const _StartupErrorPage({required this.error});

  @override
  State<_StartupErrorPage> createState() => _StartupErrorPageState();
}

class _StartupErrorPageState extends State<_StartupErrorPage> {
  bool _saving = false;

  Future<void> _export() async {
    setState(() => _saving = true);
    try {
      await BackupService().exportBackup();
    } catch (e) {
      if (mounted) {
        showAppSnack(context, 'Backup tidak bisa dibuat: $e',
            tone: Tone.danger);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Donkap POS')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const EmptyState(
            icon: Icons.error_outline_rounded,
            title: 'Aplikasi gagal dibuka',
            message: 'Data toko tidak dihapus. Simpan backup dulu, lalu tutup '
                'dan buka lagi aplikasinya. Jika masih gagal, kirim backup '
                'dan pesan di bawah ke pembuat aplikasi.',
          ),
          InfoBanner(
            icon: Icons.info_outline_rounded,
            tone: Tone.danger,
            message: '${widget.error}',
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton.icon(
          onPressed: _saving ? null : _export,
          icon: const Icon(Icons.save_alt_rounded),
          label: const Text('Simpan Backup'),
        ),
      ),
    );
  }
}
