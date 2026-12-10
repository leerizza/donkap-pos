---
name: build-install
description: Build release APK and install to connected Android device for donkap-pos. Use when user says "build", "install ke hp", "coba di hp", or wants to test on device.
---

## Steps

1. `adb devices` — confirm the phone is listed as `device`.
2. If Hive models changed: `dart run build_runner build --delete-conflicting-outputs`
3. `flutter analyze` and `flutter test`
4. Build (release signing is required; the build fails without `android/key.properties`):
```bash
flutter build apk --release --target-platform android-arm   # J2 Prime (32-bit ARM)
```
5. Install keeping data (`flutter install` refuses Android 6):
```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## Notes
- Never uninstall the app on a merchant/test phone without asking: it deletes all Hive data.
- A debug-signed APK cannot install over the release-signed app (signature mismatch).
- Check crashes with `adb logcat -d | grep " I flutter"`.
