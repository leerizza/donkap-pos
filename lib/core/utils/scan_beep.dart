import 'package:flutter/services.dart';

/// Scan beep, played natively. On Android it uses the media volume: the system
/// volume is silenced whenever the phone is on vibrate.
class ScanBeep {
  static const channel = MethodChannel('id.donkap.pos/beep');

  static Future<void> play() => channel.invokeMethod<void>('play');
}
