import Flutter
import flutter_local_notifications
import native_geofence
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    NativeGeofencePlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    // Set before launch ends, or iOS drops the press that launched the app.
    UNUserNotificationCenter.current().delegate = self
    // Done and Snooze on a reminder run in an engine of their own.
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    // Siri, Shortcuts and Control Center intents run in here; their links
    // wait in the channel until Dart is ready for them.
    NewNoteRouter.open = { LaunchActionChannel.shared.open($0) }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SkippyClipboard") {
      registerClipboard(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SkippyLaunchActions") {
      LaunchActionChannel.shared.attach(messenger: registrar.messenger())
    }
  }

  /// A reminder's button is answered in the background, and the plugin tells
  /// iOS it is finished before Dart has started. This holds the app awake
  /// long enough to save the answer.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let plain = [UNNotificationDefaultActionIdentifier, UNNotificationDismissActionIdentifier]
    if !plain.contains(response.actionIdentifier) {
      stayAwake(seconds: 25)
    }
    super.userNotificationCenter(
      center, didReceive: response, withCompletionHandler: completionHandler)
  }

  private func stayAwake(seconds: TimeInterval) {
    let app = UIApplication.shared
    var task = UIBackgroundTaskIdentifier.invalid
    let end = {
      app.endBackgroundTask(task)
      task = .invalid
    }
    task = app.beginBackgroundTask(expirationHandler: end)
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: end)
  }

  /// Puts a PNG the app hands over on the pasteboard, for "Copy image".
  private func registerClipboard(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "skippy/clipboard", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "copyImage",
        let png = call.arguments as? FlutterStandardTypedData
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      UIPasteboard.general.setData(png.data, forPasteboardType: "public.png")
      result(true)
    }
  }
}
