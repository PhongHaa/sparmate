import Flutter
import UIKit

/// iOS 27 bắt buộc dùng UIScene lifecycle: cửa sổ do FlutterSceneDelegate (khai báo trong
/// Info.plist) tạo, còn plugin đăng ký khi engine ngầm định khởi tạo xong.
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
