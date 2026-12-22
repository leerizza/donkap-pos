import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:permission_handler/permission_handler.dart';

class EscPos {
  static const List<int> init = [0x1B, 0x40];
  static const List<int> alignCenter = [0x1B, 0x61, 0x01];
  static const List<int> alignLeft = [0x1B, 0x61, 0x00];
  static const List<int> alignRight = [0x1B, 0x61, 0x02];
  static const List<int> boldOn = [0x1B, 0x45, 0x01];
  static const List<int> boldOff = [0x1B, 0x45, 0x00];
  static const List<int> textNormal = [0x1D, 0x21, 0x00];
  static const List<int> textLarge = [0x1D, 0x21, 0x11];
  static const List<int> lineFeed = [0x0A];

  static const _replacements = {
    '–': '-',
    '—': '-',
    '‘': "'",
    '’': "'",
    '“': '"',
    '”': '"',
    '×': 'x',
    '…': '...',
    '·': '-',
    '•': '-',
    '°': 'o',
    '²': '2',
    '³': '3',
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'ç': 'c',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ñ': 'n',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'À': 'A',
    'Á': 'A',
    'Â': 'A',
    'Ã': 'A',
    'Ä': 'A',
    'Å': 'A',
    'Ç': 'C',
    'È': 'E',
    'É': 'E',
    'Ê': 'E',
    'Ë': 'E',
    'Ì': 'I',
    'Í': 'I',
    'Î': 'I',
    'Ï': 'I',
    'Ñ': 'N',
    'Ò': 'O',
    'Ó': 'O',
    'Ô': 'O',
    'Õ': 'O',
    'Ö': 'O',
    'Ù': 'U',
    'Ú': 'U',
    'Û': 'U',
    'Ü': 'U',
    'Ý': 'Y',
  };

  /// Thermal printers only know their own 1-byte code page: anything
  /// outside printable ASCII would print as garbage, so it is mapped to a
  /// plain lookalike or '?'.
  static String ascii(String text) {
    final out = StringBuffer();
    for (final ch in text.runes.map(String.fromCharCode)) {
      final c = ch.codeUnitAt(0);
      if (ch.length == 1 && c >= 0x20 && c <= 0x7E) {
        out.write(ch);
      } else {
        out.write(_replacements[ch] ?? '?');
      }
    }
    return out.toString();
  }

  static List<int> text(String text) => ascii(text).codeUnits;
}

/// Bluetooth transport to the thermal printer. Receipt layout lives in
/// ReceiptService.
class PrinterHelper {
  static final PrinterHelper _instance = PrinterHelper._internal();
  factory PrinterHelper() => _instance;
  PrinterHelper._internal();

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  /// Android 12+ needs BLUETOOTH_SCAN/CONNECT, older Android location.
  Future<bool> checkPermission() async {
    final statuses = await [
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location,
    ].request();
    return statuses.values.every((status) => status.isGranted);
  }

  Future<List<BluetoothInfo>> getBondedDevices() async {
    try {
      return await PrintBluetoothThermal.pairedBluetooths;
    } catch (e) {
      return [];
    }
  }

  Future<bool> connect(String macAddress) async {
    try {
      final result =
          await PrintBluetoothThermal.connect(macPrinterAddress: macAddress);
      _isConnected = result;
      return result;
    } catch (e) {
      _isConnected = false;
      return false;
    }
  }

  Future<bool> disconnect() async {
    try {
      final result = await PrintBluetoothThermal.disconnect;
      _isConnected = !result;
      return result;
    } catch (e) {
      return false;
    }
  }

  /// The printer may have been switched off since we connected: asks the
  /// plugin instead of trusting the cached flag.
  Future<bool> refreshConnection() async {
    try {
      _isConnected = await PrintBluetoothThermal.connectionStatus;
    } catch (e) {
      _isConnected = false;
    }
    return _isConnected;
  }

  /// True only when the printer accepted the bytes.
  Future<bool> writeBytes(List<int> bytes) async {
    if (!await refreshConnection()) return false;
    try {
      final ok = await PrintBluetoothThermal.writeBytes(bytes);
      if (!ok) _isConnected = false;
      return ok;
    } catch (e) {
      _isConnected = false;
      return false;
    }
  }

  Future<bool> printText(String text) => writeBytes(EscPos.text(text));
}
