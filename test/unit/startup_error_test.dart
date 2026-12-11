import 'dart:ui';

import 'package:billing_app/core/widgets/startup_error_app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (width, textScale) in [(320.0, 1.0), (360.0, 1.3)]) {
    testWidgets('layar gagal buka muat di ${width.toInt()}dp × $textScale',
        (tester) async {
      tester.view.physicalSize = Size(width * 1.5, 640 * 1.5);
      tester.view.devicePixelRatio = 1.5;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(StartupErrorApp(
          error: StateError('HiveError: box "products" rusak di frame 12')));
      await tester.pumpAndSettle();

      expect(find.text('Aplikasi gagal dibuka'), findsOneWidget);
      expect(find.textContaining('box "products" rusak'), findsOneWidget);
      expect(find.text('Simpan Backup'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
