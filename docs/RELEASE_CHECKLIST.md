# Release checklist

## Signing (never change)
- [ ] `applicationId` is `id.donkap.pos`
- [ ] `android/key.properties` present and complete; keystore
      `~/.donkap-keys/donkap-pos-release.jks` exists **and is backed up off this Mac**
- [ ] `flutter build apk --release` succeeds (it now **fails** when signing is missing;
      `DONKAP_ALLOW_DEBUG_SIGNED_RELEASE=1` is for local tests only — never distribute)
- [ ] `keytool -printcert -jarfile <apk>` shows `CN=Donkap POS` and SHA-256
      `26:84:F4:87:…:53:67`

## Quality gates
- [ ] `flutter analyze` — no errors or warnings
- [ ] `flutter test` — all pass (record the count in TEST_REPORT.md)
- [ ] `dart run build_runner build --delete-conflicting-outputs` after model changes
- [ ] Version bumped in `pubspec.yaml` (`versionCode` must increase)

## Device checks (Android 6 J2 Prime and one Android 10+)
- [ ] Install over the previous release with `adb install -r` (data kept)
- [ ] Existing products/transactions/kasbon visible after update
- [ ] Sale cash, QRIS, kasbon; cancel a sale; record a purchase
- [ ] Kill the app during a sale → reopen → sale complete or absent, never half
- [ ] Backup, restore the same file, restore a broken file (data unchanged)
- [ ] Scanner, Bluetooth print, share receipt
