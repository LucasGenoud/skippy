import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The Mac's menu bar, which the macOS runner reports clicks from.
const _channel = MethodChannel('skippy/menu');
const _openSettings = 'openSettings';

/// Calls [onSettings] when Preferences is picked in the menu bar; null stops.
void onMenuSettings(VoidCallback? onSettings) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.macOS) {
    return;
  }
  _channel.setMethodCallHandler(
    onSettings == null
        ? null
        : (call) async {
            if (call.method != _openSettings) {
              throw MissingPluginException();
            }
            onSettings();
          },
  );
}
