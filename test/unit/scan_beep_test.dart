import 'package:billing_app/core/utils/scan_beep.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('beep scan memanggil channel native', () async {
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(ScanBeep.channel, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(ScanBeep.channel, null));

    await ScanBeep.play();

    expect(calls, ['play']);
  });
}
