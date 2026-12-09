import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

/// The languages the app is written in, plus following the device.
enum AppLanguage {
  system(null),
  english(Locale('en')),
  french(Locale('fr'));

  /// Null follows the device.
  final Locale? locale;

  const AppLanguage(this.locale);
}

/// Strings for code that has no [BuildContext]: stores, formatters, alarms.
///
/// The app's builder keeps [current] on the language the app is showing, so
/// it only lags a widget's own lookup for the frame a switch happens in.
abstract final class L10n {
  static const fallback = Locale('en');

  /// The device's language until the app's builder says otherwise, which is
  /// also what a background isolate (a geofence firing) keeps.
  static AppLocalizations current = lookupAppLocalizations(
    resolve(PlatformDispatcher.instance.locale),
  );

  /// The supported language closest to [locale], English when none is.
  static Locale resolve(Locale? locale) {
    for (final supported in AppLocalizations.supportedLocales) {
      if (supported.languageCode == locale?.languageCode) {
        return supported;
      }
    }
    return fallback;
  }

  /// Points [current] at [locale]'s strings.
  static void use(Locale locale) {
    current = lookupAppLocalizations(resolve(locale));
  }
}

extension L10nContext on BuildContext {
  /// This screen's strings. Under a bare app with no delegates, as in widget
  /// tests, falls back to [L10n.current].
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ??
      L10n.current;
}

/// Calendar names, stored in each catalogue as one comma-separated string.
extension CalendarNames on AppLocalizations {
  /// January first.
  List<String> get monthNames => monthsLong.split(',');

  /// January first.
  List<String> get monthShortNames => monthsShort.split(',');

  /// Monday first, as [DateTime.weekday] counts.
  List<String> get weekdayNames => weekdaysLong.split(',');

  /// Monday first, as [DateTime.weekday] counts.
  List<String> get weekdayShortNames => weekdaysShort.split(',');
}
