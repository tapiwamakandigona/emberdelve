// test/widget_test.dart — UI smoke tests. The overhauled screens run ambient
// looping animations (ember drift, node-glow pulse, logotype sparks), so these
// tests use bounded pumps instead of pumpAndSettle, which would never settle.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/tour.dart';
import 'package:emberdelve/data/tracks.dart';
import 'package:emberdelve/sim/daily.dart';
import 'package:emberdelve/sim/sim.dart';
import 'package:emberdelve/ui/fx.dart';
import 'package:emberdelve/ui/logo.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:emberdelve/ui/widgets.dart';
import 'package:emberdelve/game/tips.dart';

/// Pump frames for roughly [ms] of animation time without waiting to settle.
Future<void> pumpFor(WidgetTester tester, int ms) async {
  const step = 50;
  for (var t = 0; t < ms; t += step) {
    await tester.pump(const Duration(milliseconds: step));
  }
}

void main() {
  testWidgets('title renders the logotype and Delve enters the map', (
    tester,
  ) async {
    final c = GameController(); // no boot(): starts at title
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
    );
    await pumpFor(tester, 400);

    // The wordmark is drawn (EmberLogotype), not a plain Text widget.
    expect(find.byType(EmberLogotype), findsOneWidget);
    expect(find.text('EMBERDELVE'), findsNothing);
    expect(find.text('Delve'), findsOneWidget);

    // Start a run directly (avoids the wall-clock seed path being flaky).
    c.startRun(character: 'kindler', seed: 1); // pinned for determinism
    await pumpFor(tester, 800);

    // Map phase renders the top bar resources.
    expect(c.phase, equals('map'));
    expect(find.text('GOLD'), findsOneWidget);
    expect(find.text('EMBERS'), findsWidgets);
    await pumpFor(tester, 800); // drain implicit animations before teardown
  });

  testWidgets('combat renders die faces and rolling triggers the tray', (
    tester,
  ) async {
    final c = GameController();
    // v0.3.1 F11: the first-ever fight shows the tutorial overlay, which
    // absorbs taps; this test drives combat directly, so mark it seen.
    c.meta.tutorialSeen = true;
    c.meta.tipsSeen.addAll(ContextTips.all);
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
    );
    // Pinned seed: keep this test deterministic (seed 1's first reachable
    // node is a fight, so the walk below always lands in combat).
    c.startRun(character: 'kindler', seed: 1);
    await pumpFor(tester, 700);

    // Walk into the first reachable node until a fight starts.
    final map = c.state!['map'] as Map;
    final edges = (map['edges'] as Map).cast<String, List>();
    var guard = 0;
    while (c.phase == 'map' && guard++ < 10) {
      final position = (c.state!['map'] as Map)['position'] as int;
      final next = (edges['$position'] as List).cast<int>().first;
      c.apply({'type': 'choose_node', 'node': next});
      await pumpFor(tester, 700);
      if (c.phase == 'reward') c.apply({'type': 'choose_reward', 'index': 0});
      if (c.phase == 'rest') c.apply({'type': 'rest'});
      if (c.phase == 'shop') c.apply({'type': 'leave_shop'});
      if (c.phase == 'event') c.apply({'type': 'event_choose', 'option': 1});
      await pumpFor(tester, 700);
    }
    if (c.phase != 'player_turn') return; // map had no early fight; fine

    await pumpFor(tester, 2200); // outlast a possible name-plate splash
    expect(find.byType(DieChip), findsWidgets);
    expect(find.text('Roll'), findsOneWidget);
    await tester.tap(find.text('Roll'));
    await pumpFor(tester, 900); // tumble cascade completes
    expect(find.text('Attack'), findsOneWidget);
    expect(find.text('Block'), findsOneWidget);
    await pumpFor(tester, 800); // drain implicit animations before teardown
  });

  testWidgets('boon screen offers 1-of-3 and skip enters the map', (
    tester,
  ) async {
    final c = GameController();
    // v0.84.0: pre-hear the catalog so the once-ever song-credit toast
    // cannot float over the buttons this test taps.
    c.meta.heardTracks.addAll([for (final t in gramophoneTracks) t.key]);
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
    );
    c.startRun(character: 'kindler', boons: true, seed: 1);
    await pumpFor(tester, 700);

    expect(c.phase, equals('boon'));
    expect(find.text('Choose a boon'), findsOneWidget);
    for (var i = 1; i <= 3; i++) {
      expect(find.byKey(ValueKey('boon-$i')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('boon-skip')));
    await pumpFor(tester, 700);
    expect(c.phase, equals('map'));
    await pumpFor(tester, 800); // drain implicit animations before teardown
  });

  testWidgets('picking a boon applies its effect and enters the map', (
    tester,
  ) async {
    final c = GameController();
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
    );
    // Seed 1 offers [steady_hand, ward_start, kindled_cache]; slot 1 grants
    // a die, growing the pool from 3 to 4.
    c.startRun(character: 'kindler', boons: true, seed: 1);
    await pumpFor(tester, 700);
    expect(c.phase, equals('boon'));
    final before = ((c.state!['player'] as Map)['dice'] as List).length;
    await tester.tap(find.byKey(const ValueKey('boon-1')));
    await pumpFor(tester, 700);
    expect(c.phase, equals('map'));
    final after = ((c.state!['player'] as Map)['dice'] as List).length;
    expect(after, equals(before + 1));
    await pumpFor(tester, 800);
  });

  testWidgets('risky reroll: gated to unassigned dice, once per turn', (
    tester,
  ) async {
    final c = GameController();
    // v0.3.1 F11: the first-ever fight shows the tutorial overlay, which
    // absorbs taps; this test drives combat directly, so mark it seen.
    c.meta.tutorialSeen = true;
    // v0.180.0 The Held Hand: the tour's action beats now hold every
    // tap outside the spotlit anchor; this test drives combat directly,
    // so stamp the tour seen too.
    c.meta.tourSeenVersion = tourVersion;
    c.tour = TourDirector(seenVersion: tourVersion);
    c.meta.tipsSeen.addAll(ContextTips.all);
    // v0.84.0: pre-hear the catalog so the once-ever song-credit toast
    // cannot float over the buttons this test taps.
    c.meta.heardTracks.addAll([for (final t in gramophoneTracks) t.key]);
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
    );
    // Seed 1: the first reachable node is a fight.
    c.startRun(character: 'kindler', seed: 1);
    await pumpFor(tester, 700);
    final map = c.state!['map'] as Map;
    final edges = (map['edges'] as Map).cast<String, List>();
    final position = map['position'] as int;
    c.apply({
      'type': 'choose_node',
      'node': (edges['$position'] as List).cast<int>().first,
    });
    await pumpFor(tester, 1200); // flame-wipe into combat
    expect(c.phase, equals('player_turn'));

    await tester.tap(find.text('Roll'));
    await pumpFor(tester, 2200); // tumble + combo call-outs drain

    // Control present and enabled before use.
    expect(find.textContaining('Risky reroll'), findsOneWidget);

    // Assign die 1 (block is instant, no choreography) so it is off-limits.
    c.apply({'type': 'assign', 'die': 1, 'action': 'block'});
    await pumpFor(tester, 300);

    await tester.tap(find.textContaining('Risky reroll'));
    await pumpFor(tester, 300);
    expect(find.textContaining('Pick dice to reroll'), findsOneWidget);
    expect(find.text('Reroll (0)'), findsOneWidget);

    // Tapping the ASSIGNED die never joins the selection.
    await tester.tap(find.byType(DieChip).at(0), warnIfMissed: false);
    await pumpFor(tester, 300);
    expect(find.text('Reroll (0)'), findsOneWidget);

    // An unassigned die does.
    await tester.tap(find.byType(DieChip).at(1), warnIfMissed: false);
    await pumpFor(tester, 300);
    expect(find.text('Reroll (1)'), findsOneWidget);

    await tester.tap(find.text('Reroll (1)'));
    await pumpFor(tester, 2200); // retumble + call-outs drain

    // Spent for this turn: sim flag set, control disabled.
    expect((c.state!['player'] as Map)['risky_used'], isTrue);
    expect(find.text('Reroll spent'), findsOneWidget);
    await pumpFor(tester, 800);
  });

  test(
    'stale/corrupt autosaves are cleared; healthy v4 saves restore',
    () async {
      final dir = await Directory.systemTemp.createTemp('emberdelve_test');
      final f = File('${dir.path}/emberdelve_run.json');

      // v3 (pre-SIM_VERSION-4) autosave: rejected, cleared, fresh start.
      await f.writeAsString(
        jsonEncode({'version': 3, 'phase': 'map', 'player': {}}),
      );
      final c = GameController(saveDirOverride: dir.path);
      await c.boot();
      expect(c.sim, isNull, reason: 'stale save must not restore');
      expect(await f.exists(), isFalse, reason: 'stale save must be deleted');

      // Corrupt v4 snapshot: Sim.restore throws; boot survives and clears.
      await f.writeAsString(jsonEncode({'version': 4, 'phase': 'map'}));
      await c.boot();
      expect(c.sim, isNull);
      expect(await f.exists(), isFalse);

      // Healthy mid-run v4 snapshot still restores.
      final sim = Sim(7)..apply({'type': 'start_run', 'character': 'kindler'});
      await f.writeAsString(jsonEncode(sim.snapshot()));
      await c.boot();
      expect(c.phase, equals('map'));
      for (var i = 0; i < 10; i++) {
        try {
          await dir.delete(recursive: true);
          break;
        } on FileSystemException {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      }
    },
  );

  testWidgets('daily delve starts the shared seeded run', (tester) async {
    final c = GameController();
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
    );
    await pumpFor(tester, 400);
    expect(find.textContaining('Daily Delve'), findsOneWidget);

    c.startDailyRun(character: 'kindler');
    await pumpFor(tester, 700);
    // Daily runs open on the boon pick and carry the date label; the seed is
    // the shared dailySeed of the device's local date.
    expect(c.phase, equals('boon'));
    expect(c.dailyDate, isNotNull);
    final now = DateTime.now();
    expect(c.sim!.runSeed, equals(dailySeed(now.year, now.month, now.day)));
    await pumpFor(tester, 800);
  });

  testWidgets('summary offers a fast Delve again into the boon pick', (
    tester,
  ) async {
    final c = GameController();
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
    );
    c.startRun(character: 'kindler', seed: 1);
    await pumpFor(tester, 700);
    // Force a terminal phase through the sim's own command surface: walk the
    // run with a trivial policy until it ends (bounded).
    var guard = 0;
    while (c.phase != 'run_won' && c.phase != 'run_lost' && guard++ < 400) {
      switch (c.phase) {
        case 'map':
          final m = c.state!['map'] as Map;
          final e = (m['edges'] as Map).cast<String, List>();
          final p = m['position'] as int;
          c.apply({
            'type': 'choose_node',
            'node': (e['$p'] as List).cast<int>().first,
          });
          break;
        case 'player_turn':
          c.apply({'type': 'roll'});
          c.apply({'type': 'end_turn'});
          break;
        case 'reward':
          c.apply({'type': 'choose_reward', 'index': 0});
          break;
        case 'rest':
          c.apply({'type': 'rest'});
          break;
        case 'shop':
          c.apply({'type': 'leave_shop'});
          break;
        case 'event':
          c.apply({'type': 'event_choose', 'option': 1});
          break;
      }
    }
    // Rolling without assigning loses the run quickly.
    expect(c.phase, anyOf('run_won', 'run_lost'));
    await pumpFor(tester, 2500); // outlast the terminal-hold choreography
    expect(find.text('Delve again'), findsOneWidget);
    // The build recap makes the terminal story longer. Exercise the real
    // scroll-to-control path instead of tapping an off-screen RenderBox.
    await tester.ensureVisible(find.text('Delve again'));
    await pumpFor(tester, 100);
    await tester.tap(find.text('Delve again'));
    await pumpFor(tester, 900);
    expect(c.phase, equals('boon')); // straight into the pick, no title
    await pumpFor(tester, 800);
  });

  testWidgets('character screen lists all delvers', (tester) async {
    final c = GameController();
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
    );
    await pumpFor(tester, 300);
    // The title column is scroll-safe; on the small test viewport the button
    // can sit below the fold, so bring it into view before tapping.
    await tester.ensureVisible(find.text('Choose a delver'));
    await pumpFor(tester, 100);
    await tester.tap(find.text('Choose a delver'));
    await pumpFor(tester, 700);
    // Top cards render; lower ones are lazily built when scrolled into view.
    expect(find.text('The Kindler'), findsOneWidget);
    expect(find.text('The Warden'), findsOneWidget);
    expect(find.text('NEXT UNLOCK — THE WARDEN'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('The Ascetic'),
      find.byType(Scrollable).first,
      const Offset(0, -200),
    );
    expect(find.text('The Ascetic'), findsOneWidget);
    await pumpFor(tester, 800); // drain implicit animations before teardown
  });
  // --- v0.3.1 fix-pass coverage (docs/FIX_PLAN_v0.3.1.md) --------------------

  testWidgets('F4: long event option labels wrap instead of clipping', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEmberTheme(),
        home: const Scaffold(
          body: SizedBox(
            width: 380, // phone-width column like the event screen
            child: EmberButton('TRADE (LOSE A RANDOM DIE, GAIN A RANDOM DIE)'),
          ),
        ),
      ),
    );
    await tester.pump();
    // No RenderFlex overflow exception and the full text is present.
    expect(tester.takeException(), isNull);
    expect(find.textContaining('GAIN A RANDOM DIE'), findsOneWidget);
  });

  test('F5: event choices produce a concrete outcome toast', () {
    final c = GameController();
    // Walk seeds until one has an event on a start-adjacent node.
    for (var seed = 1; seed <= 300; seed++) {
      c.startRun(seed: seed);
      final map = c.state!['map'] as Map;
      final position = map['position'] as int;
      final out = ((map['edges'] as Map)['$position'] as List).cast<int>();
      int? eventNode;
      for (final n in out) {
        if (((map['nodes'] as Map)['$n'] as Map)['kind'] == 'event') {
          eventNode = n;
          break;
        }
      }
      if (eventNode == null) continue;
      c.apply({'type': 'choose_node', 'node': eventNode});
      if (c.phase != 'event') continue;
      c.flash = null;
      c.apply({'type': 'event_choose', 'option': 1});
      expect(
        c.flash,
        isNotNull,
        reason: 'event resolved silently (seed $seed)',
      );
      expect(c.flash, isNot(equals('Not allowed')));
      return;
    }
    fail('no start-adjacent event node found in 300 seeds');
  });

  test('F10: abandonRun discards the run without banking embers', () {
    final c = GameController();
    c.startRun(seed: 7);
    final embersBefore = c.meta.embers;
    final runsBefore = c.meta.runsPlayed;
    c.abandonRun();
    expect(c.sim, isNull);
    expect(c.meta.embers, equals(embersBefore));
    expect(c.meta.runsPlayed, equals(runsBefore + 1));
  });

  testWidgets('reward screen presents flip cards and picking one works', (
    tester,
  ) async {
    final c = GameController();
    c.meta.tutorialSeen = true;
    c.meta.tipsSeen.addAll(ContextTips.all);
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
    );
    // Seed 2: the alternating bot below reaches the first reward alive
    // (verified with a headless sim probe; seed 1 dies to its first elite).
    c.startRun(character: 'kindler', seed: 2);
    await pumpFor(tester, 400);

    // Walk into the first fight and brute-force it with attacks.
    var guard = 0;
    while (c.phase != 'reward' && guard++ < 60) {
      final phase = c.phase;
      if (phase == 'map') {
        final map = c.state!['map'] as Map;
        final pos = map['position'] as int;
        final edges = ((map['edges'] as Map)['$pos'] as List).cast<int>();
        c.apply({'type': 'choose_node', 'node': edges.first});
      } else if (phase == 'player_turn') {
        c.apply({'type': 'roll'});
        final n = ((c.state!['player'] as Map)['dice'] as List).length;
        for (var i = 1; i <= n && c.phase == 'player_turn'; i++) {
          // Alternate attack/block like the overflow probe's bot — pure
          // aggression dies before the first reward on some seeds.
          c.apply({
            'type': 'assign',
            'die': i,
            'action': i.isEven ? 'block' : 'attack',
          });
        }
        if (c.phase == 'player_turn') c.apply({'type': 'end_turn'});
      } else if (phase == 'event') {
        c.apply({'type': 'event_choose', 'choice': 1});
      } else if (phase == 'rest') {
        c.apply({'type': 'rest'});
      } else if (phase == 'shop') {
        c.apply({'type': 'leave_shop'});
      } else if (phase == 'keystone') {
        // v7: the first won fight offers a keystone before its die reward.
        c.apply({'type': 'choose_keystone', 'index': 1});
      } else {
        break; // run_lost or something unexpected: fail below
      }
      await pumpFor(tester, 250);
    }
    expect(c.phase, equals('reward'));
    await pumpFor(tester, 300);

    // Flip cards render (one per offer), face-down first then auto-flip.
    final offers = (c.state!['offers'] as List).cast<String>();
    expect(offers, isNotEmpty);
    for (var i = 0; i < offers.length; i++) {
      expect(find.byKey(ValueKey('reward-${offers[i]}-$i')), findsOneWidget);
    }
    // Let every stagger + flip finish, then pick the first card by tapping.
    await pumpFor(tester, 220 + offers.length * 240 + 600);
    final before = ((c.state!['player'] as Map)['dice'] as List).length;
    await tester.tap(
      find.byKey(ValueKey('reward-${offers[0]}-0')),
      warnIfMissed: false,
    );
    await pumpFor(tester, 600);
    expect(
      ((c.state!['player'] as Map)['dice'] as List).length,
      equals(before + 1),
    );
    await pumpFor(tester, 800); // drain implicit animations before teardown
  });

  testWidgets('rest at full HP offers an enabled exit back to the map', (
    tester,
  ) async {
    // Regression (play session 2026-07-24): at full HP with nothing forgeable
    // the rest button was disabled and the screen had no other exit — a
    // soft-locked run. The button must stay tappable and lead to the map.
    final c = GameController();
    c.meta.tutorialSeen = true;
    c.meta.tipsSeen.addAll(ContextTips.all);
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
    );
    c.startRun(character: 'kindler', seed: 1);
    await pumpFor(tester, 400);
    c.sim!.phase = 'rest'; // walk straight into a rest hollow at full HP
    c.notifyListeners();
    await pumpFor(tester, 500);

    expect(find.text('Move on — fully rested'), findsOneWidget);
    await tester.tap(find.text('Move on — fully rested'), warnIfMissed: false);
    await pumpFor(tester, 500);
    expect(c.phase, equals('map'));
    // A 0-HP "rest" is a move, not a heal — no toast.
    expect(c.flash, isNull);
    await pumpFor(tester, 600); // drain animations before teardown
  });

  testWidgets('damage and text pops finish without framework exceptions', (
    tester,
  ) async {
    // Regression (play session 2026-07-24): the pop scale curves fed
    // (f - a) / (1 - a) into Curve.transform un-clamped; at f == 1.0 float
    // error produced 1.0000000000000002 and tripped the [0, 1] assert on the
    // final frame of every pop.
    var done = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEmberTheme(),
        home: Scaffold(
          body: Stack(
            children: [
              DamagePop(amount: 7, onDone: () => done++),
              TextPop(
                text: 'PAIR +2',
                color: Colors.amber,
                onDone: () => done++,
              ),
            ],
          ),
        ),
      ),
    );
    await pumpFor(tester, 1200); // both run to completion
    expect(done, equals(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'intent/burn badges never cover the enemy HP bar on squeezed screens',
    (tester) async {
      // Regression (owner screenshot 2026-07-24): with a fat dice pool on a
      // short phone the stage collapsed, its content was top-aligned, and the
      // intent+burn pills drew straight over the enemy HP bar — which then
      // looked half-empty at 28/28. The stage row is now floor-pinned and the
      // badge lift clamps to the stage's real headroom.
      tester.view.physicalSize = const Size(320, 568) * 2.0;
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      final c = GameController();
      c.meta.tutorialSeen = true;
      c.meta.tipsSeen.addAll(ContextTips.all);
      await tester.pumpWidget(
        MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
      );
      c.startRun(character: 'kindler', seed: 1);
      // Fat 12-die pool so the tray takes its full budget.
      c.sim!.player['dice'] = [
        for (var i = 0; i < 12; i++)
          ['d4', 'd6', 'd8', 'd10', 'd12', 'd6'][i % 6],
      ];
      await pumpFor(tester, 400);
      final map = c.state!['map'] as Map;
      final edges = (map['edges'] as Map).cast<String, List>();
      var guard = 0;
      while (c.phase == 'map' && guard++ < 10) {
        final position = (c.state!['map'] as Map)['position'] as int;
        final next = (edges['$position'] as List).cast<int>().first;
        c.apply({'type': 'choose_node', 'node': next});
        await pumpFor(tester, 500);
        if (c.phase == 'reward') c.apply({'type': 'choose_reward', 'index': 0});
        if (c.phase == 'rest') c.apply({'type': 'rest'});
        if (c.phase == 'shop') c.apply({'type': 'leave_shop'});
        if (c.phase == 'event') c.apply({'type': 'event_choose', 'option': 1});
        await pumpFor(tester, 500);
      }
      if (c.phase != 'player_turn') return; // no early fight on this seed; fine
      // Burn stacks widen the badge row — the worst case from the screenshot.
      c.sim!.enemy!['burn'] = 3;
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      c.notifyListeners();
      await pumpFor(tester, 2400); // outlast the name-plate splash
      final badge = find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_IntentBadge',
      );
      expect(badge, findsOneWidget);
      final badgeRect = tester.getRect(badge);
      for (final bar in tester.widgetList(find.byType(StatBar))) {
        final barRect = tester.getRect(find.byWidget(bar));
        expect(
          badgeRect.overlaps(barRect),
          isFalse,
          reason: 'intent badge $badgeRect must not cover StatBar $barRect',
        );
      }
      await pumpFor(tester, 600); // drain animations before teardown
    },
  );
}
