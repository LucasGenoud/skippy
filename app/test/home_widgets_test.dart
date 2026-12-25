import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/util/home_widgets.dart';

void main() {
  // Android looks the provider up by name, and a miss is only ever logged.
  test('the Android widget is refreshed under the name it has', () {
    final name = kAndroidWidgetProvider.split('.').last;
    final package = kAndroidWidgetProvider.substring(
      0,
      kAndroidWidgetProvider.length - name.length - 1,
    );
    final source = File(
      'android/app/src/main/kotlin/${package.replaceAll('.', '/')}/$name.kt',
    );

    expect(source.existsSync(), isTrue, reason: source.path);
    expect(source.readAsStringSync(), contains('package $package\n'));
  });
}
