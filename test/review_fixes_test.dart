// The December critique, item by item: each test fails on the build it was
// written against (0.190.0+223).
import 'dart:io';
import 'package:emberdelve/audio/foe_sounds.dart';
import 'package:emberdelve/audio/audio_service.dart';
import 'package:emberdelve/data/enemies.dart';
import 'package:emberdelve/data/deep.dart';
import 'package:emberdelve/data/events.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/delve_code.dart';
import 'package:emberdelve/game/rumor.dart';
import 'package:emberdelve/game/tips.dart';
import 'package:emberdelve/game/tour.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/sim.dart';
import 'package:emberdelve/ui/art.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:emberdelve/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<GameController> fight(WidgetTester t, {Size size = const Size(390, 780)}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final c = GameController(
    saveDirOverride: Directory.systemTemp.createTempSync().path,
  );
  c.meta
    ..tutorialSeen = true
    ..tourSeenVersion = 9999
    ..runsPlayed = 2;
  c.meta.tipsSeen.addAll(ContextTips.all);
  c.tour = TourDirector(seenVersion: 9999);
  await t.pumpWidget(MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)));
  c.startRun(character: 'kindler', seed: 1, curve: true);
  for (var i = 0; i < 40 && c.phase != 'player_turn'; i++) {
    c.apply(botCmd(c.sim!)!);
  }
  await run(t, 2600);
  return c;
}

Future<void> run(WidgetTester t, int ms) async {
  for (var i = 0; i < ms; i += 50) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Finder button(String label) =>
    find.byWidgetPredicate((w) => w is EmberButton && w.label == label);

void main() {
  for (final gap in [80, 150, 300, 500]) {
    testWidgets('a second tap on Roll after $gap ms never costs the turn', (t) async {
      final c = await fight(t);
      final at = t.getCenter(button('Roll'));
      final turn = c.state!['turn'];
      await t.tapAt(at);
      await run(t, gap);
      await t.tapAt(at);
      await run(t, 2500);
      expect(c.state!['turn'], turn);
      expect(c.sim!.player['rolled'], isNotNull);
      expect(button('Cancel'), findsNothing, reason: 'nor open the reroll');
    });
  }

  testWidgets('End turn with dice in hand asks once, and a double tap is not a yes', (t) async {
    final c = await fight(t);
    await t.tap(button('Roll'));
    await run(t, 900);
    final turn = c.state!['turn'];
    final end = find.byKey(const ValueKey('end-turn-early'));
    await t.tap(end);
    await run(t, 150);
    await t.tap(end);
    await run(t, 2000);
    expect(c.state!['turn'], turn);
    expect(find.textContaining('unused'), findsOneWidget);
    await t.tap(end);
    await run(t, 2600);
    expect(c.state!['turn'], isNot(turn));
  });

  for (final size in [const Size(320, 568), const Size(360, 740), const Size(390, 780)]) {
    testWidgets('the stage and hand hold still through a roll at $size', (t) async {
      final c = await fight(t, size: size);
      final foe = find.byKey(ValueKey('enemy-${c.sim!.enemy!['id']}'));
      final y = t.getBottomLeft(foe).dy, die = t.getTopLeft(find.byType(DieChip).first).dy;
      await t.tap(button('Roll'));
      await run(t, 1400);
      expect(t.getBottomLeft(foe).dy, closeTo(y, 3));
      expect(t.getTopLeft(find.byType(DieChip).first).dy, closeTo(die, 3));
    });
  }

  testWidgets('the ember total keeps every digit', (t) async {
    final c = await fight(t);
    for (final n in [54, 109, 1240]) {
      c.sim!.run!['embers'] = n;
      c.sim!.phase = 'run_lost';
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      c.notifyListeners();
      await run(t, 2000);
      final f = find.byKey(const ValueKey('settling-count'));
      expect(find.descendant(of: f, matching: find.text('$n')), findsOneWidget);
      final need = TextPainter(
        text: TextSpan(text: '$n', style: t.widget<Text>(find.descendant(of: f, matching: find.byType(Text))).style),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(t.getSize(f).width, greaterThan(need.width));
      c.sim!.phase = 'map';
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      c.notifyListeners();
      await run(t, 900);
    }
  });

  testWidgets('a first visit is one button and no locks', (t) async {
    t.view.physicalSize = const Size(780, 1560);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final c = GameController(saveDirOverride: Directory.systemTemp.createTempSync().path);
    await t.pumpWidget(MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)));
    await run(t, 600);
    expect(button('Delve'), findsOneWidget);
    for (final key in ['tavern-button', 'quests-button', 'bell-story', 'difficulty-hard', 'forge-hint']) {
      expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
    }
    expect(find.byIcon(Icons.lock), findsNothing);
    c.startRun(character: 'kindler', boons: true, seed: 3);
    await run(t, 1500);
    expect(find.byKey(const ValueKey('choose-oath')), findsNothing);
  });

  testWidgets('Back inside a run asks before leaving', (t) async {
    await fight(t);
    await t.binding.handlePopRoute();
    await run(t, 500);
    expect(find.text('Leave the delve?'), findsOneWidget);
  });

  test('rumors read as English for every boss', () {
    for (var s = 1; s <= 24; s++) {
      expect(rumorForSeed(s), isNot(contains(RegExp('the the', caseSensitive: false))));
    }
  });

  group('the rising curve', () {
    test('is off unless asked for: same seeds, same hashes', () {
      for (var s = 1; s <= 40; s++) {
        expect(playRun(s).sim.run!.containsKey('curve'), isFalse);
      }
    });

    test('moves deaths off the first two fights and gives the boss teeth', () {
      ({int early, int met, int beat, int wins}) sample(bool curve) {
        var early = 0, met = 0, beat = 0, wins = 0;
        for (var s = 1; s <= 200; s++) {
          final sim = playRun(s, curve: curve).sim;
          final won = sim.phase == 'run_won';
          if (won) wins++;
          if (won || sim.enemy?['boss'] == true) met++;
          if (won) beat++;
          if (!won && (sim.run!['fights_won'] as int) < 2) early++;
        }
        return (early: early, met: met, beat: beat, wins: wins);
      }

      final a = sample(false), b = sample(true);
      expect(b.early * 3, lessThan(a.early));
      expect(b.beat / b.met, lessThan(a.beat / a.met));
      expect(b.beat / b.met, greaterThan(.6));
    });

    test('no fire on the first step, no guard-only opening turn', () {
      for (var s = 1; s <= 120; s++) {
        final sim = Sim(s)..apply({'type': 'start_run', 'curve': true});
        final nodes = (sim.map!['nodes'] as Map).values.cast<Map>();
        expect(nodes.where((n) => n['layer'] == 2 && n['kind'] == 'rest'), isEmpty);
        for (var i = 0; i < 60 && sim.enemy == null; i++) {
          sim.apply(botCmd(sim)!);
        }
        if (sim.enemy != null && sim.enemy!['boss'] != true) {
          expect((sim.enemy!['pattern'] as List).first['kind'], isNot('block'));
        }
      }
    });

    test('survives a save, and its code replays the same rules', () {
      final sim = Sim(9)..apply({'type': 'start_run', 'curve': true});
      expect(Sim.restore(sim.snapshot()).run!['curve'], isTrue);
      final code = encodeDelveCode(
        seed: 9, character: 'warden', difficulty: 'normal', ascension: 0, curve: true)!;
      expect(decodeDelveCode(code)!.curve, isTrue);
      expect(decodeDelveCode(code)!.character, 'warden');
      final old = encodeDelveCode(
        seed: 9, character: 'warden', difficulty: 'normal', ascension: 0)!;
      expect(old.length, 'DELVE-'.length + 10);
      expect(decodeDelveCode(old)!.curve, isFalse);
    });

    test('shared runs keep the classic numbers', () {
      final c = GameController(saveDirOverride: Directory.systemTemp.createTempSync().path);
      c.startDailyRun(character: 'kindler');
      expect(c.sim!.run!.containsKey('curve'), isFalse);
      c.endToTitle();
      c.startRun(character: 'kindler', boons: true);
      expect(c.sim!.run!['curve'], isTrue);
    });
  });

  test('every foe has a hit and a voice that exist', () {
    for (final id in enemiesOrder) {
      expect(AudioService.sfxPaths, contains(hitSoundFor(id)));
      expect(AudioService.sfxPaths, contains(voiceFor(id)));
    }
    expect(hitSoundFor('ember_beetle'), 'hit_shell');
    expect(hitSoundFor('ashen_colossus'), 'hit_stone');
  });

  test('every painted event scene is on disk and names a real event', () {
    for (final e in Art.eventScenes.entries) {
      expect(File('assets/images/rooms/ev_${e.key}.webp').existsSync(), isTrue);
      for (final id in e.value) {
        expect(
          events.containsKey(id) || deepEvents.containsKey(id),
          isTrue,
          reason: id,
        );
      }
    }
  });
}
