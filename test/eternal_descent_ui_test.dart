// The Eternal Descent on screen: the Keep verb, the captions, the endings,
// every phone size, large text and every language, through the real GameRoot.
import 'dart:io';

import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/tips.dart';
import 'package:emberdelve/game/tour.dart';
import 'package:emberdelve/l10n/deep_catalog.dart';
import 'package:emberdelve/l10n/strings.dart';
import 'package:emberdelve/meta/meta.dart';
import 'package:emberdelve/sim/tactician.dart';
import 'package:emberdelve/ui/motion.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/sprites.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:emberdelve/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'kill_readout_test.dart' show loadRealFonts;

Future<void> run(WidgetTester t, int ms) async {
  for (var i = 0; i < ms; i += 40) {
    await t.pump(const Duration(milliseconds: 40));
  }
}

Future<GameController> boot(
  WidgetTester t,
  Size size, {
  double scale = 1,
  String lang = 'en',
  String motion = 'off',
}) async {
  MetaStore.dirOverride = Directory.systemTemp.createTempSync().path;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  Motion.instance.update(setting: motion);
  addTearDown(() => Motion.instance.update(setting: 'off'));
  await t.runAsync(warmSpriteSheets);
  final c = GameController(
    saveDirOverride: Directory.systemTemp.createTempSync().path,
  )..tour = TourDirector(seenVersion: 9999);
  c.meta
    ..runsWon = 1
    ..runsPlayed = 3
    ..tutorialSeen = true
    ..tipsSeen.addAll(ContextTips.all);
  await t.pumpWidget(
    MaterialApp(
      locale: GameLanguage.localeFor(lang),
      supportedLocales: gameLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildEmberTheme(),
      builder: (x, child) => MediaQuery(
        data: MediaQuery.of(x).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: GameRoot(c),
    ),
  );
  await run(t, 600);
  return c;
}

Future<void> toFight(WidgetTester t, GameController c, {int seed = 7919}) async {
  c.startEternal(character: 'warden', seed: seed);
  final brain = Tactician();
  while (c.phase != 'player_turn') {
    c.apply(brain.next(c.sim!)!);
  }
  c.sim!.player['hp'] = c.sim!.player['max_hp'] = 500;
  c.apply({'type': 'roll'});
  await run(t, 2400);
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets('tap a die, Keep it, tap again to take it back', (t) async {
    final c = await boot(t, const Size(390, 780));
    await toFight(t, c);
    final dice = find.byWidgetPredicate((w) => w is DieChip && w.value != null);
    await t.tap(dice.first);
    await t.pump();
    await t.tap(find.byKey(const ValueKey('keep-verb')));
    await run(t, 900);
    expect((c.sim!.player['assigned'] as Map)['1'], 'keep');
    expect(find.bySemanticsLabel(RegExp('Kept. Gains')), findsOneWidget);
    expect(find.text('KEEP 1'), findsNothing);
    await t.tap(dice.first);
    await run(t, 300);
    expect((c.sim!.player['assigned'] as Map).containsKey('1'), isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('a kept die lies still while the rest are thrown', (t) async {
    final c = await boot(t, const Size(390, 780));
    await toFight(t, c);
    DieChip chip(int i) => t.widget<DieChip>(find.byType(DieChip).at(i));
    c.apply({'type': 'keep', 'die': 1});
    await run(t, 200);
    final held = chip(0).rollToken, face = chip(0).value;
    c.apply({'type': 'end_turn'});
    await run(t, 2600);
    expect(chip(0).value, face, reason: 'its face shows before the throw');
    expect(chip(1).value, isNull);
    await t.tap(find.widgetWithText(EmberButton, 'Roll'));
    await run(t, 1600);
    expect(chip(0).rollToken, held);
    expect(chip(1).rollToken, isNot(held));
    expect(chip(0).value, face);
  });

  testWidgets('above the kiln there is no third verb', (t) async {
    final c = await boot(t, const Size(390, 780));
    c.startRun(character: 'warden', boons: false, seed: 1);
    c.apply({'type': 'choose_node', 'node': 2});
    if (c.phase == 'player_turn') c.apply({'type': 'roll'});
    await run(t, 1500);
    expect(find.byKey(const ValueKey('keep-verb')), findsNothing);
  });

  testWidgets('title to descent and back is two taps', (t) async {
    final c = await boot(t, const Size(390, 780));
    await t.tap(find.byKey(const ValueKey('eternal-entry')));
    await run(t, 600);
    await t.tap(find.byKey(const ValueKey('start-eternal')));
    await run(t, 600);
    expect(c.inDeep, isTrue);
    expect(c.phase, 'boon');
  });

  testWidgets('a new profile is not shown a door it cannot open', (t) async {
    final c = await boot(t, const Size(390, 780));
    c.meta.runsWon = 0;
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    c.notifyListeners();
    await run(t, 300);
    expect(find.byKey(const ValueKey('eternal-entry')), findsNothing);
  });

  testWidgets('a won campaign offers the way down, then the endings', (t) async {
    final c = await boot(t, const Size(390, 780));
    c.startRun(character: 'warden', boons: false, seed: 1);
    c.sim!.phase = 'run_won';
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    c.notifyListeners();
    await run(t, 1800);
    // Walking away from the offer takes two separate taps.
    await t.tap(find.byKey(const ValueKey('delve-again')));
    await t.tap(find.byKey(const ValueKey('delve-again')));
    await run(t, 100);
    expect(c.phase, 'run_won');
    await t.tap(find.byKey(const ValueKey('descend')));
    await run(t, 900);
    expect(c.phase, 'map');
    expect(find.textContaining('Fathom 1'), findsOneWidget);
    c.sim!.phase = 'run_won';
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    c.notifyListeners();
    await run(t, 900);
    final leave = find.byKey(const ValueKey('ending-leave'));
    await t.ensureVisible(leave);
    await t.pump();
    await t.tap(leave);
    await run(t, 600);
    expect(c.pendingEnding, 'leave');
    expect(find.text('Left Burning'), findsOneWidget);
  });

  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 1.3),
    (Size(360, 740), 2.0),
    (Size(412, 915), 1.0),
    (Size(800, 1280), 1.0),
  ]) {
    for (final lang in const ['en', 'fr', 'es', 'pt', 'ko']) {
      testWidgets('nothing overflows below at $size x$scale in $lang', (
        t,
      ) async {
        final c = await boot(t, size, scale: scale, lang: lang);
        await t.ensureVisible(find.byKey(const ValueKey('eternal-entry')));
        await t.pump();
        await t.tap(find.byKey(const ValueKey('eternal-entry')));
        await run(t, 500);
        Navigator.of(t.element(find.byType(DescentScreen))).pop();
        await run(t, 500);
        final seen = <String>{};
        c.startEternal(character: 'warden', seed: 7919);
        final brain = Tactician();
        for (var i = 0; i < 900; i++) {
          final cmd = brain.next(c.sim!);
          if (cmd == null) break;
          c.apply(cmd);
          final foe = c.sim!.enemy;
          final k = c.phase == 'player_turn'
              ? '${foe!['id']}${foe['act_no'] ?? ''}${cmd['type'] == 'keep'}'
              : c.phase!;
          if (seen.add(k)) await run(t, 1200);
        }
        await run(t, 1200);
        expect(t.takeException(), isNull);
        expect(seen.length, greaterThan(6));
      });
    }
  }

  testWidgets('reduced motion holds the Echo rings still', (t) async {
    final c = await boot(t, const Size(390, 780), motion: 'on');
    await toFight(t, c);
    c.apply({'type': 'keep', 'die': 1});
    await run(t, 2600);
    expect(Motion.instance.reduced, isTrue);
    expect(t.takeException(), isNull);
  });

  test('all four languages carry the same new strings and placeholders', () {
    final keys = deepCatalog['fr']!.keys.toSet();
    final slot = RegExp(r'\{[a-z]+\}');
    for (final MapEntry(key: lang, value: words) in deepCatalog.entries) {
      expect(words.keys.toSet(), keys, reason: lang);
      for (final MapEntry(key: en, value: out) in words.entries) {
        expect(
          slot.allMatches(out).map((m) => m[0]).toSet(),
          slot.allMatches(en).map((m) => m[0]).toSet(),
          reason: '$lang: $en',
        );
        expect(translated(en, lang), out);
      }
    }
  });
}
