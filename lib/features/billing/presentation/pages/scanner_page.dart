import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_beep/flutter_beep.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:vibration/vibration.dart';

import '../../../../core/theme/app_theme.dart';
import '../widgets/barcode_formats.dart';

/// Full-screen one-shot scanner. Pops with the scanned value.
/// Reads only product barcodes, or with [qris] only QR codes.
class ScannerPage extends StatefulWidget {
  final bool qris;

  const ScannerPage({super.key, this.qris = false});

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> {
  late final _formats =
      widget.qris ? const [BarcodeFormat.qrCode] : productBarcodeFormats;
  late final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    returnImage: false,
    formats: _formats,
  );
  bool _done = false;
  bool _torch = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_done) return;
    final value = firstCode(capture, _formats);
    if (value == null) return;
    _done = true;
    FlutterBeep.beep();
    if (await Vibration.hasVibrator() == true) Vibration.vibrate(duration: 80);
    if (mounted) context.pop(value);
  }

  /// For labels the camera cannot read (damaged, wrinkled, low light).
  Future<void> _typeBarcode() async {
    final ctrl = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ketik barcode'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'Nomor di bawah barcode'),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Pakai'),
          ),
        ],
      ),
    );
    if (value != null && value.isNotEmpty && mounted) {
      _done = true;
      context.pop(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (_, error, __) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    error.errorCode == MobileScannerErrorCode.permissionDenied
                        ? 'Izin kamera ditolak. Buka Pengaturan > Aplikasi > Donkap POS > Izin, lalu izinkan Kamera. Atau ketik barcode di bawah.'
                        : 'Kamera tidak bisa dibuka. Ketik barcode di bawah.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ),
              ),
            ),
            Center(
              child: Container(
                width: widget.qris ? 240 : 260,
                height: widget.qris ? 240 : 160,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 2),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, spreadRadius: 2000),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Tutup',
                      onPressed: () => context.pop(),
                      style:
                          IconButton.styleFrom(backgroundColor: Colors.white24),
                      icon:
                          const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                    const Spacer(),
                    IconButton.filledTonal(
                      tooltip: _torch ? 'Matikan lampu' : 'Nyalakan lampu',
                      onPressed: () {
                        _controller.toggleTorch();
                        setState(() => _torch = !_torch);
                      },
                      style:
                          IconButton.styleFrom(backgroundColor: Colors.white24),
                      icon: Icon(
                          _torch
                              ? Icons.flash_on_rounded
                              : Icons.flash_off_rounded,
                          color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: 32,
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.qris
                          ? 'Arahkan QRIS ke dalam kotak'
                          : 'Arahkan barcode ke dalam kotak',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700),
                    ),
                    if (!widget.qris) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _typeBarcode,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white54),
                        ),
                        icon: const Icon(Icons.keyboard_rounded),
                        label: const Text('Ketik barcode'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
