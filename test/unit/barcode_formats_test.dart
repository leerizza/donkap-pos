import 'package:billing_app/features/billing/presentation/widgets/barcode_formats.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

const _qris = Barcode(
    format: BarcodeFormat.qrCode, rawValue: '00020101021126570011ID.DANA');
const _ean = Barcode(format: BarcodeFormat.ean13, rawValue: '8992388101016');

void main() {
  test('QRIS di sebelah barcode produk tidak terbaca di kasir', () {
    const capture = BarcodeCapture(barcodes: [_qris, _ean]);
    expect(firstCode(capture, productBarcodeFormats), '8992388101016');
  });

  test('hanya QRIS yang terlihat: tidak ada yang terbaca', () {
    const capture = BarcodeCapture(barcodes: [_qris]);
    expect(firstCode(capture, productBarcodeFormats), isNull);
    expect(productBarcodeFormats, isNot(contains(BarcodeFormat.qrCode)));
  });

  test('mode QRIS di halaman Toko hanya membaca QR', () {
    const capture = BarcodeCapture(barcodes: [_ean, _qris]);
    expect(firstCode(capture, const [BarcodeFormat.qrCode]),
        startsWith('000201'));
  });

  test('nilai kosong dilewati', () {
    const capture = BarcodeCapture(barcodes: [
      Barcode(format: BarcodeFormat.ean13, rawValue: ''),
      Barcode(format: BarcodeFormat.code128, rawValue: 'ABC-1'),
    ]);
    expect(firstCode(capture, productBarcodeFormats), 'ABC-1');
  });
}
