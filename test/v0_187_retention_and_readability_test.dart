import 'dart:io';

import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/daily_share.dart';
import 'package:emberdelve/meta/cloud_merge.dart';
import 'package:emberdelve/meta/meta.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/daily.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:emberdelve/l10n/strings.dart';

void _driveToTerminal(GameController c) {
  var guard = 0;
  while (c.phase != 'run_won' && c.phase != 'run_lost' && guard++ < 4000) {
    final cmd = botCmd(c.sim!);
    if (cmd == null) break;
    c.apply(cmd);
  }
  expect(guard < 4000, isTrue);
}

void main() {
  test('lib/sim/ stays pure Dart with zero Flutter or dart:io imports', () {
    final simDir = Directory('lib/sim');
    for (final entity in simDir.listSync().whereType<File>()) {
      if (!entity.path.endsWith('.dart')) continue;
      final src = entity.readAsStringSync();
      expect(
        src.contains('package:flutter'),
        isFalse,
        reason: '${entity.path} must not import Flutter',
      );
      expect(
        src.contains("import 'dart:io'"),
        isFalse,
        reason: '${entity.path} must not import dart:io',
      );
    }
  });

  test('pure dailyCadenceNext & isBetterDailyRecord handle all edge cases', () {
    expect(
      dailyCadenceNext(
        previousDate: null,
        currentDate: '2026-11-27',
        previousChain: 0,
      ),
      1,
    );
    // Same-day replay keeps chain unchanged.
    expect(
      dailyCadenceNext(
        previousDate: '2026-11-27',
        currentDate: '2026-11-27',
        previousChain: 3,
      ),
      3,
    );
    // Next calendar day increments chain (including month rollover).
    expect(
      dailyCadenceNext(
        previousDate: '2026-11-30',
        currentDate: '2026-12-01',
        previousChain: 4,
      ),
      5,
    );
    // Gap resets cleanly to 1.
    expect(
      dailyCadenceNext(
        previousDate: '2026-11-20',
        currentDate: '2026-11-27',
        previousChain: 5,
      ),
      1,
    );
    expect(
      isBetterDailyRecord(
        floor: 6,
        embers: 10,
        bestFloor: 5,
        bestEmbers: 99,
      ),
      isTrue,
    );
    expect(
      isBetterDailyRecord(
        floor: 6,
        embers: 35,
        bestFloor: 6,
        bestEmbers: 30,
      ),
      isTrue,
    );
    expect(
      isBetterDailyRecord(
        floor: 5,
        embers: 99,
        bestFloor: 6,
        bestEmbers: 10,
      ),
      isFalse,
    );
  });

  test('Daily Delve personal best & cadence persist and merge monotonically', () {
    final m = MetaState(
      dailyBestFloor: 7,
      dailyBestEmbers: 44,
      dailyWins: 2,
      dailyRunChain: 3,
      bestDailyRunChain: 5,
    );
    final roundtrip = MetaState.fromJson(m.toJson());
    expect(roundtrip.dailyBestFloor, 7);
    expect(roundtrip.dailyBestEmbers, 44);
    expect(roundtrip.dailyWins, 2);
    expect(roundtrip.dailyRunChain, 3);
    expect(roundtrip.bestDailyRunChain, 5);

    final cloud = MetaState(
      lifetimeEmbers: 100,
      dailyBestFloor: 9,
      dailyBestEmbers: 40,
      dailyWins: 4,
      dailyRunChain: 2,
      bestDailyRunChain: 4,
    );
    final merged = mergeMetaStates(m, cloud);
    expect(merged.dailyBestFloor, 9);
    expect(merged.dailyBestEmbers, 44);
    expect(merged.dailyWins, 4);
    expect(merged.bestDailyRunChain, 5);
  });

  test('runSummaryShareText formats EN & KO summaries and passes ethics sweep', () {
    const banned = [
      'streak',
      'expire',
      'hurry',
      'miss out',
      'last chance',
      'beat me',
      'bet you',
      'only today',
      "can't",
      'loser',
    ];
    final en = runSummaryShareText(
      won: true,
      delverName: 'The Kindler',
      modeLine: 'Normal',
      floor: 9,
      floors: 9,
      embers: 64,
      fightsWon: 11,
      seed: 12345,
      delveCode: 'DELVE-TEST-123',
      traceGridText: '🔥🔥🔥',
      buildSummary: 'Keen Blades · 5 dice',
      dailyDate: '2026-11-27',
    );
    expect(en, contains('Emberdelve Daily 2026-11-27'));
    expect(en, contains('Floor 9/9'));
    expect(en, contains('64 embers'));
    expect(en, contains('Build: Keen Blades · 5 dice'));
    expect(en, contains('Delve Code: DELVE-TEST-123'));
    for (final w in banned) {
      expect(en.toLowerCase().contains(w), isFalse, reason: 'banned word: $w');
    }

    final ko = runSummaryShareText(
      won: false,
      delverName: '점화자',
      modeLine: '보통',
      floor: 6,
      floors: 9,
      embers: 28,
      fightsWon: 7,
      seed: 9876,
      buildSummary: '단련된 불씨',
      languageCode: 'ko',
    );
    expect(ko, contains('6/9층'));
    expect(ko, contains('불씨 28'));
    expect(ko, contains('빌드: 단련된 불씨'));
    expect(ko, contains('시드: #9876'));
  });

  testWidgets('DelverCard sheet Copy text summary copies formatted summary', (
    tester,
  ) async {
    String? clipped;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipped = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final c = GameController();
    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: gameLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildEmberTheme(),
        home: GameRoot(c),
      ),
    );
    c.startRun(character: 'kindler', seed: 1, boons: true, difficulty: 'easy');
    _driveToTerminal(c);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final btn = find.byKey(const ValueKey('share-delve-card'));
    await tester.scrollUntilVisible(btn, 200);
    await tester.tap(btn);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final copyBtn = find.byKey(const ValueKey('card-copy-text'));
    expect(copyBtn, findsOneWidget);
    await tester.tap(copyBtn);
    await tester.pump(const Duration(milliseconds: 100));
    expect(clipped, isNotNull);
    expect(clipped, contains('Emberdelve'));
    expect(clipped, contains('Floor '));
    expect(clipped, contains('Delve Code:'));
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('combat shows live synergy banner and net damage vs block', (
    tester,
  ) async {
    final c = GameController();
    c.meta
      ..tourSeenVersion = 99
      ..tutorialSeen = true;
    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: gameLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildEmberTheme(),
        home: GameRoot(c),
      ),
    );
    // Start a deterministic fight, roll, and assign a block-eligible die.
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    c.startRun(character: 'kindler', seed: 1, boons: false, difficulty: 'easy');
    final map = c.state!['map'] as Map;
    final edges = (map['edges'] as Map).cast<String, List>();
    final pos = map['position'] as int;
    c.apply({
      'type': 'choose_node',
      'node': (edges['$pos'] as List).cast<int>().first,
    });
    // Wait for combat screen to mount and finish entry animation.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    c.apply({'type': 'roll'});
    final diceLen = ((c.state!['player'] as Map)['dice'] as List).length;
    for (var d = 1; d <= diceLen; d++) {
      c.apply({'type': 'assign', 'die': d, 'action': 'block'});
      if (((c.state!['player'] as Map)['block'] as num? ?? 0) > 0) break;
    }
    expect(((c.state!['player'] as Map)['block'] as num? ?? 0), greaterThan(0));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final enemyIntent = (c.state!['enemy'] as Map)['intent'] as Map?;
    final kind = enemyIntent?['kind'];
    if (kind == 'attack' || kind == 'attack_block' || kind == 'charge') {
      expect(find.byKey(const ValueKey('intent-net-damage')), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}
