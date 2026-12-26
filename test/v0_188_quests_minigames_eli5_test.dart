import 'dart:io';

import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/tips.dart';
import 'package:emberdelve/l10n/strings.dart';
import 'package:emberdelve/meta/cloud_merge.dart';
import 'package:emberdelve/meta/meta.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/crucible_levels.dart';
import 'package:emberdelve/sim/minigames.dart';
import 'package:emberdelve/ui/motion.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/screens/bounties_screen.dart';
import 'package:emberdelve/ui/screens/tavern_hub_screen.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:emberdelve/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => Motion.instance.reset());

  test('new sim modules stay pure Dart with zero Flutter or dart:io imports', () {
    for (final name in [
      'lib/sim/bounties.dart',
      'lib/sim/minigames.dart',
      'lib/sim/crucible_levels.dart',
    ]) {
      final src = File(name).readAsStringSync();
      expect(src.contains('package:flutter'), isFalse);
      expect(src.contains("import 'dart:io'"), isFalse);
    }
  });

  test('CinderRollGame & AnvilStrikeGame deterministic simulation rules', () {
    final game = CinderRollGame(seed: 42);
    var safety = 0;
    while (!game.finished && safety++ < 40) {
      final out = game.rollPlayer();
      if (!out.busted && game.currentPot >= 10) {
        game.bankPot();
      }
    }
    expect(game.finished, isTrue);

    final anvil = AnvilStrikeGame();
    final r1 = anvil.strike(0.50);
    expect(r1.grade, AnvilGrade.perfect);
    expect(r1.sparksEarned, 2);
    final r2 = anvil.strike(anvil.sweetCenter);
    expect(r2.grade, AnvilGrade.perfect);
    final r3 = anvil.strike(anvil.sweetCenter);
    expect(r3.finished, isTrue);
    expect(r3.totalEmbersReward, 25);
  });

  test('MetaState round-trips and cloud-merges bounties and crucible clears', () {
    final local = MetaState(
      bountyStats: {'damage_dealt': 30, 'cinder_roll_wins': 1},
      claimedBounties: {'first_spark'},
      clearedCrucibles: {'magma_foundry'},
    );
    final cloud = MetaState(
      bountyStats: {'damage_dealt': 15, 'cinder_roll_wins': 3},
      claimedBounties: {'shield_wall'},
      clearedCrucibles: {'obsidian_spire'},
    );
    final roundTripped = MetaState.fromJson(local.toJson());
    expect(roundTripped.bountyStats['damage_dealt'], 30);
    expect(roundTripped.claimedBounties, contains('first_spark'));
    expect(roundTripped.clearedCrucibles, contains('magma_foundry'));

    final merged = mergeMetaStates(local, cloud);
    expect(merged.bountyStats['damage_dealt'], 30);
    expect(merged.bountyStats['cinder_roll_wins'], 3);
    expect(merged.claimedBounties, containsAll(['first_spark', 'shield_wall']));
    expect(
      merged.clearedCrucibles,
      containsAll(['magma_foundry', 'obsidian_spire']),
    );
  });

  testWidgets('BountiesScreen claims completed quest and awards Embers', (
    tester,
  ) async {
    final c = GameController();
    c.meta.bountyStats['damage_dealt'] = 25;
    final before = c.meta.embers;

    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: BountiesScreen(c)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final claimBtn = find.byKey(const ValueKey('claim-first_spark'));
    expect(claimBtn, findsOneWidget);
    await tester.tap(claimBtn);
    await tester.pump(const Duration(milliseconds: 100));

    expect(c.meta.claimedBounties, contains('first_spark'));
    expect(c.meta.embers, before + 15);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('TavernHubScreen plays Cinder Roll, Anvil Strike, and shows Crucible Levels', (
    tester,
  ) async {
    Motion.instance.update(setting: 'on');
    final c = GameController();
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: TavernHubScreen(c)),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Tab 0: Cinder Roll
    expect(find.byKey(const ValueKey('cinder-roll-btn')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cinder-roll-btn')));
    await tester.pump(const Duration(milliseconds: 100));

    // Tab 1: Anvil Strike
    await tester.tap(find.byKey(const ValueKey('tavern-tab-1')));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('anvil-strike-btn')));
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.byKey(const ValueKey('anvil-reset-btn')), findsOneWidget);
    expect(c.meta.embers, greaterThan(0));

    // Tab 2: Crucible Levels
    await tester.tap(find.byKey(const ValueKey('tavern-tab-2')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.byKey(ValueKey('crucible-${crucibleLevels.first.id}')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('ELI5 Coach Banner guides first-time player through Steps 1-3', (
    tester,
  ) async {
    final c = GameController();
    c.meta
      ..runsPlayed = 0
      ..tourSeenVersion = 99
      ..tutorialSeen = true
      ..tipsSeen.addAll(ContextTips.all);
    c.startRun(character: 'kindler', seed: 5, boons: false);
    var guard = 0;
    while (c.phase != 'player_turn' && guard++ < 50) {
      final cmd = botCmd(c.sim!);
      if (cmd == null) break;
      c.apply(cmd);
    }

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: gameLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildEmberTheme(),
        home: GameRoot(c),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Step 1: before roll
    expect(find.byKey(const ValueKey('eli5-coach-banner')), findsOneWidget);
    expect(find.textContaining('Step 1: Tap ROLL'), findsOneWidget);

    // Roll -> Step 2
    await tester.tap(find.byWidgetPredicate((w) => w is EmberButton && w.label == 'Roll'));
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.textContaining('Step 2: Tap a bright die'), findsOneWidget);

    // Tap die -> Step 3
    await tester.tap(find.byType(DieChip).first);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Step 3: Tap ATTACK'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    c.dispose();
  });
}
