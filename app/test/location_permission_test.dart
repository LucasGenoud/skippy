import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/util/location_geofences.dart';

const _channel = MethodChannel('flutter.baseflow.com/permissions/methods');

// The plugin's wire values.
const _locationAlways = 4;
const _denied = 0;
const _granted = 1;
const _permanentlyDenied = 4;

void main() {
  // iOS answers the "Always" request while its prompt is still up, always
  // with a refusal. Only the status read once the prompt has closed counts.
  testWidgets('the "Always" prompt is waited out before its answer is read', (
    tester,
  ) async {
    var always = _denied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      if (call.method == 'checkPermissionStatus') {
        return call.arguments == _locationAlways ? always : _granted;
      }
      if (call.method == 'requestPermissions') {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        return {_locationAlways: _permanentlyDenied};
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));

    bool? granted;
    LocationGeofences.instance.requestReminderPermissions().then(
      (value) => granted = value,
    );
    await tester.pump(const Duration(seconds: 5));
    expect(granted, isNull, reason: 'the prompt is still open');

    always = _granted;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    expect(granted, isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
