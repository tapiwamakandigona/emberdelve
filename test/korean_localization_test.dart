import 'dart:convert';
import 'dart:io';

import 'package:emberdelve/audio/settings.dart';
import 'package:emberdelve/data/dice.dart';
import 'package:emberdelve/data/enemies.dart';
import 'package:emberdelve/data/relics.dart';
import 'package:emberdelve/l10n/catalog.dart';
import 'package:emberdelve/l10n/strings.dart';
import 'package:emberdelve/ui/language_picker.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:emberdelve/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    GameLanguage.choice.value = 'system';
  });

  test('Korean (ko) is wired into choices, supported locales, and settings', () {
    expect(languageChoices['ko'], '한국어');
    expect(gameLocales, contains(const Locale('ko')));
    expect(GameLanguage.localeFor('ko'), const Locale('ko'));
    expect(GameLanguage.validChoice('ko'), 'ko');
    expect(AudioSettings.fromJson({'language': 'ko'}).language, 'ko');
  });

  test('all 5 ARB files exist and have zero missing keys', () {
    final arbDir = Directory('lib/l10n/arb');
    expect(arbDir.existsSync(), isTrue);
    final locales = ['en', 'fr', 'es', 'pt', 'ko'];
    final maps = <String, Map<String, dynamic>>{};
    for (final loc in locales) {
      final f = File('lib/l10n/arb/app_$loc.arb');
      expect(f.existsSync(), isTrue, reason: 'Missing ARB for $loc');
      maps[loc] = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    }
    final enKeys = maps['en']!.keys.where((k) => !k.startsWith('@')).toSet();
    expect(enKeys.length, greaterThanOrEqualTo(250));
    for (final loc in locales) {
      final keys = maps[loc]!.keys.where((k) => !k.startsWith('@')).toSet();
      expect(keys, enKeys, reason: 'Key mismatch in app_$loc.arb');
      for (final k in keys) {
        final v = maps[loc]![k];
        expect(v is String && v.isNotEmpty, isTrue, reason: 'Empty $loc:$k');
      }
    }
  });

  test('every die, relic, relic description, and enemy has Korean Hangul', () {
    final hangul = RegExp(r'[가-힣]');
    for (final id in diceOrder) {
      final d = dice[id]!;
      final ko = translated(d.name, 'ko');
      expect(hangul.hasMatch(ko), isTrue, reason: 'Missing Korean die: ${d.name}');
    }
    for (final id in relicsOrder) {
      final r = relics[id]!;
      final koName = translated(r.name, 'ko');
      final koText = translated(r.text, 'ko');
      expect(hangul.hasMatch(koName), isTrue, reason: 'Missing Korean relic name: ${r.name}');
      expect(hangul.hasMatch(koText), isTrue, reason: 'Missing Korean relic text: ${r.text}');
    }
    for (final e in enemies.values) {
      final ko = translated(e.name, 'ko');
      expect(hangul.hasMatch(ko), isTrue, reason: 'Missing Korean enemy: ${e.name}');
    }
    for (final entry in interfaceCatalog['ko']!.entries) {
      expect(
        hangul.hasMatch(entry.value),
        isTrue,
        reason: 'Interface key not in Hangul: ${entry.key} -> ${entry.value}',
      );
    }
  });

  testWidgets('device ko_KR resolves Hangul and LanguagePicker selects 한국어', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('ko', 'KR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: gameLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildEmberTheme(),
        home: Scaffold(body: EmberButton('Roll', onTap: () {})),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('굴리기'), findsOneWidget);

    await tester.pumpWidget(
      ValueListenableBuilder<String>(
        valueListenable: GameLanguage.choice,
        builder: (context, code, _) => MaterialApp(
          locale: GameLanguage.localeFor(code),
          supportedLocales: gameLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: buildEmberTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: LanguagePicker(
                onChanged: (value) => GameLanguage.choice.value = value,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('game-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('한국어').last);
    await tester.pumpAndSettle();
    expect(GameLanguage.choice.value, 'ko');
    expect(find.text('언어'), findsOneWidget);
  });
}
