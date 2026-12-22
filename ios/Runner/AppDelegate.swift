import AudioToolbox
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let registrar = self.registrar(forPlugin: "ScanBeep") {
      FlutterMethodChannel(name: "id.donkap.pos/beep", binaryMessenger: registrar.messenger())
        .setMethodCallHandler { call, result in
          if call.method == "play" {
            AudioServicesPlaySystemSound(1256)
            result(nil)
          } else {
            result(FlutterMethodNotImplemented)
          }
        }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
