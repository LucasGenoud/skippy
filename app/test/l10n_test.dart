import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/l10n/l10n.dart';

Map<String, dynamic> _catalogue(String locale) =>
    jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
        as Map<String, dynamic>;

Iterable<String> _messages(Map<String, dynamic> arb) =>
    arb.keys.where((key) => !key.startsWith('@'));

void main() {
  test('French translates every English message', () {
    final english = _messages(_catalogue('en')).toSet();
    final french = _messages(_catalogue('fr')).toSet();
    expect(english.difference(french), isEmpty);
    expect(french.difference(english), isEmpty);
  });

  test('a device language resolves to the closest supported one', () {
    expect(L10n.resolve(const Locale('fr', 'CA')), const Locale('fr'));
    expect(L10n.resolve(const Locale('en', 'GB')), const Locale('en'));
    expect(L10n.resolve(const Locale('de')), L10n.fallback);
    expect(L10n.resolve(null), L10n.fallback);
  });

  test('every catalogue names twelve months and seven weekdays', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final strings = lookupAppLocalizations(locale);
      expect(strings.monthNames, hasLength(12), reason: '$locale');
      expect(strings.monthShortNames, hasLength(12), reason: '$locale');
      expect(strings.weekdayNames, hasLength(7), reason: '$locale');
      expect(strings.weekdayShortNames, hasLength(7), reason: '$locale');
    }
  });

  testWidgets('a French app shows French strings', (tester) async {
    late AppLocalizations strings;
    await tester.pumpWidget(
      MaterialApp(
        locale: AppLanguage.french.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) {
            strings = context.l10n;
            return Text(context.l10n.settingsLanguage);
          },
        ),
      ),
    );

    expect(find.text('Langue'), findsOneWidget);
    expect(strings.notesCount(1), '1 note');
    expect(strings.notesCount(3), '3 notes');
    expect(strings.filesCount(2), '2 fichiers');
  });

  test('the task count agrees with its number', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(en.tasksDone(1, 1), '1 of 1 task done');
    expect(en.tasksDone(2, 5), '2 of 5 tasks done');
    expect(fr.tasksDone(0, 3), '0 tâche faite sur 3');
    expect(fr.tasksDone(1, 1), '1 tâche faite sur 1');
    expect(fr.tasksDone(2, 5), '2 tâches faites sur 5');
  });
}
