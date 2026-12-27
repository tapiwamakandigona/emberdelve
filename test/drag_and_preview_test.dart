// The third critique pass: dragging a die, foes on the map, the anvil, and
// translations for the lines the last pass left in English.
import 'dart:convert';
import 'dart:io';
import 'package:emberdelve/data/enemies.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/foe_peek.dart';
import 'package:emberdelve/game/tips.dart';
import 'package:emberdelve/game/tour.dart';
import 'package:emberdelve/l10n/strings.dart';
import 'package:emberdelve/sim/sim.dart';
import 'package:emberdelve/sim/tactician.dart';
import 'package:emberdelve/ui/anvil_moment.dart';
import 'package:emberdelve/ui/motion.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

GameController fresh(int seed, {String who = 'kindler'}) {
  final c = GameController(
    saveDirOverride: Directory.systemTemp.createTempSync('drag').path,
  );
  c.meta
    ..tutorialSeen = true
    ..tourSeenVersion = 9999
    ..runsPlayed = 5;
  c.meta.tipsSeen.addAll([
    ...ContextTips.all,
    'badge_charge',
    'badge_counter',
    'badge_attack_block',
    'badge_stagger',
  ]);
  c.tour = TourDirector(seenVersion: 9999);
  c.debugNextRunSeed = seed;
  c.startRun(character: who, difficulty: 'easy');
  return c;
}

/// Plays on with the game's bot until [stop], or gives up.
bool playUntil(GameController c, bool Function() stop) {
  final bot = Tactician();
  for (var i = 0; i < 900 && !stop(); i++) {
    final cmd = bot.next(c.sim!);
    if (cmd == null) return false;
    c.apply(cmd);
  }
  return stop();
}

Future<void> show(WidgetTester t, GameController c, [Size? size]) async {
  t.view
    ..physicalSize = size ?? const Size(390, 780)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
  );
  await wait(t, 2600);
}

Future<void> wait(WidgetTester t, int ms) async {
  for (var i = 0; i < ms; i += 50) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Map assigned(GameController c) =>
    (c.state!['player'] as Map)['assigned'] as Map? ?? const {};

Future<GameController> rolledFight(WidgetTester t, [Size? size]) async {
  final c = fresh(11);
  expect(playUntil(c, () => c.phase == 'player_turn'), isTrue);
  await show(t, c, size);
  await t.tap(find.text('Roll'));
  await wait(t, 1500);
  return c;
}

Finder die(int i) => find.byKey(ValueKey('drag-die-$i'));

void main() {
  tearDown(() => Motion.instance.update(setting: 'system'));

  for (final size in const [Size(320, 568), Size(390, 780), Size(412, 915)]) {
    testWidgets('a die dropped on the foe strikes, $size', (t) async {
      final c = await rolledFight(t, size);
      final hp = c.sim!.enemy!['hp'] as int;
      final g = await t.startGesture(t.getCenter(die(1)));
      await g.moveBy(const Offset(0, -30));
      await t.pump();
      final zone = find.byKey(const ValueKey('drop-attack'));
      expect(zone, findsOneWidget);
      await g.moveTo(t.getCenter(zone));
      await t.pump();
      expect(find.byKey(const ValueKey('drop-attack-on')), findsOneWidget);
      expect(assigned(c)['1'], isNull, reason: 'nothing is spent until let go');
      await g.up();
      await wait(t, 2500);
      final foe = c.sim!.enemy;
      // Either the foe fell to it, or it is marked spent and the hit counted.
      if (foe != null && c.phase == 'player_turn') {
        expect(assigned(c)['1'], 'attack');
        expect(foe['hp'] as int, lessThan(hp));
      }
      expect(find.byKey(const ValueKey('drop-attack')), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('a die dropped on the delver blocks', (t) async {
    final c = await rolledFight(t);
    final g = await t.startGesture(t.getCenter(die(1)));
    await g.moveBy(const Offset(0, -30));
    await t.pump();
    await g.moveTo(t.getCenter(find.byKey(const ValueKey('drop-block'))));
    await t.pump();
    await g.up();
    await wait(t, 600);
    expect(assigned(c)['1'], 'block');
    expect((c.state!['player'] as Map)['block'], greaterThan(0));
  });

  testWidgets('a die let go over nothing is kept, and taps still work', (
    t,
  ) async {
    final c = await rolledFight(t);
    final home = t.getCenter(die(1));
    final g = await t.startGesture(home);
    await g.moveBy(const Offset(0, -30));
    await g.moveTo(home + const Offset(0, 6));
    await t.pump();
    await g.up();
    await wait(t, 300);
    expect(assigned(c), isEmpty);
    // The lifted die stays picked, so a verb finishes the move.
    await t.tap(find.text('Block'));
    await wait(t, 600);
    expect(assigned(c)['1'], 'block');
    // A spent die cannot be lifted again.
    final again = await t.startGesture(home);
    await again.moveBy(const Offset(0, -60));
    await t.pump();
    expect(find.byKey(const ValueKey('drop-attack')), findsNothing);
    await again.up();
    await wait(t, 300);
  });

  test('the map names the foe that is really there, and spends no roll', () {
    var seen = 0;
    for (var seed = 1; seed <= 25; seed++) {
      final c = fresh(seed);
      final bot = Tactician();
      for (var i = 0; i < 900; i++) {
        final cmd = bot.next(c.sim!);
        if (cmd == null) break;
        String? told;
        if (cmd['type'] == 'choose_node') {
          final map = c.sim!.map!;
          final ahead = ((map['edges'] as Map)['${map['position']}'] as List)
              .cast<int>();
          final before = jsonEncode(c.sim!.snapshot());
          final foes = peekFoes(c.sim!, ahead);
          expect(jsonEncode(c.sim!.snapshot()), before);
          told = foes[cmd['node']];
        }
        c.apply(cmd);
        if (cmd['type'] == 'choose_node') {
          if (c.phase == 'player_turn') {
            expect(told, c.sim!.enemy!['id'], reason: 'seed $seed');
            seen++;
          } else {
            expect(told, isNull, reason: 'seed $seed ${c.phase}');
          }
        }
      }
    }
    expect(seen, greaterThan(80));
  });

  test('the map also tells the truth in the Descent', () {
    final c = fresh(3)..startEternal(character: 'warden');
    expect(playUntil(c, () => c.phase == 'map'), isTrue);
    final map = c.sim!.map!;
    final ahead = ((map['edges'] as Map)['${map['position']}'] as List)
        .cast<int>();
    final foes = peekFoes(c.sim!, ahead);
    expect(foes, isNotEmpty);
    for (final e in foes.entries) {
      final copy = Sim.restore(c.sim!.snapshot())
        ..apply({'type': 'choose_node', 'node': e.key});
      expect(copy.enemy!['id'], e.value);
    }
  });

  testWidgets('a met foe is named on the map, a new one is not', (t) async {
    final c = fresh(11);
    expect(playUntil(c, () => c.phase == 'map'), isTrue);
    final map = c.sim!.map!;
    final foe = peekFoes(
      c.sim!,
      ((map['edges'] as Map)['${map['position']}'] as List).cast<int>(),
    ).values.first;
    c.meta.enemyMet.clear();
    await show(t, c);
    expect(find.text('New foe'), findsWidgets);
    expect(find.text(enemyDef(foe).name), findsNothing);
    await t.pumpWidget(const SizedBox());
    c.meta.enemyMet[foe] = 1;
    await show(t, c);
    expect(find.text(enemyDef(foe).name), findsWidgets);
    expect(t.takeException(), isNull);
  });

  Future<GameController> atRest(WidgetTester t) async {
    for (var seed = 1; seed < 40; seed++) {
      final c = fresh(seed);
      if (playUntil(c, () => c.phase == 'rest')) {
        await show(t, c);
        if (find.text('Forge').evaluate().isNotEmpty) return c;
        await t.pumpWidget(const SizedBox());
      }
    }
    fail('no rest with a forge');
  }

  testWidgets('forging shows the anvil, then forges exactly once', (t) async {
    final c = await atRest(t);
    final before = List.of((c.state!['player'] as Map)['dice'] as List);
    await t.ensureVisible(find.text('Forge').first);
    await t.pump();
    await t.tap(find.text('Forge').first);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(AnvilMoment), findsOneWidget);
    expect(c.phase, 'rest');
    await wait(t, 1800);
    expect(c.phase, 'map');
    final after = (c.state!['player'] as Map)['dice'] as List;
    var changed = 0;
    for (var i = 0; i < before.length; i++) {
      if (before[i] != after[i]) changed++;
    }
    expect(changed, 1);
  });

  testWidgets('a tap skips the anvil; Reduce Motion never shows it', (t) async {
    final c = await atRest(t);
    await t.ensureVisible(find.text('Forge').first);
    await t.pump();
    await t.tap(find.text('Forge').first);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const ValueKey('anvil-moment')));
    expect(c.phase, 'map');
    await wait(t, 1800);
    await t.pumpWidget(const SizedBox());

    Motion.instance.update(setting: 'on');
    final d = await atRest(t);
    await t.ensureVisible(find.text('Forge').first);
    await t.pump();
    await t.tap(find.text('Forge').first);
    expect(d.phase, 'map');
    await wait(t, 600);
  });

  test('lines the last pass left in English are translated', () {
    for (final lang in ['fr', 'es', 'pt', 'ko']) {
      for (final line in [
        '1 die unused · tap again',
        '{n} dice unused · tap again',
        'STRAIGHT · FREE REROLL NEXT TURN',
        'Leave the delve?',
        'Close game',
        'THE KILN',
        'THE DROWNED CITY',
        '“Your gold is no use further down.”',
        'New foe',
      ]) {
        expect(translated(line, lang), isNot(line), reason: '$lang $line');
      }
      expect(
        translated('{n} dice unused · tap again', lang, args: {'n': 3}),
        contains('3'),
      );
    }
  });
}
