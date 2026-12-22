import 'package:mobile_scanner/mobile_scanner.dart';

/// Product labels are 1D barcodes. QR codes (e.g. a QRIS sticker next to
/// the product) are ignored so they never end up in the cart or a form.
const productBarcodeFormats = [
  BarcodeFormat.ean13,
  BarcodeFormat.ean8,
  BarcodeFormat.upcA,
  BarcodeFormat.upcE,
  BarcodeFormat.code128,
  BarcodeFormat.code39,
  BarcodeFormat.code93,
  BarcodeFormat.codabar,
  BarcodeFormat.itf,
];

/// First usable value in [capture] among [formats]. The scanner is already
/// limited to [formats]; this also guards devices that ignore that limit.
String? firstCode(BarcodeCapture capture, List<BarcodeFormat> formats) =>
    capture.barcodes
        .where((b) => formats.contains(b.format))
        .map((b) => b.rawValue)
        .where((v) => v != null && v.isNotEmpty)
        .firstOrNull;
