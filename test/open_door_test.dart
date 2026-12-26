// test/open_door_test.dart — The Open Door (2026-12).
//
// Pins every door to the Ember Forge sheet in the shipped UI and what each
// one reports:
//   * the title's locked HARD segment (existing door, now tagged);
//   * the title's named-lock line (was dead text; now opens the sheet);
//   * the Settings Forge row (offered only Restore; now also opens the sheet
//     for a profile without the Forge, never for an owner);
//   * the one quiet victory panel on a won run (existing door, now tagged).
// Every opening logs `forge_sheet_opened` {source, store_state} and a buy
// tap logs `forge_buy_tapped` {source} — through TelemetryService, so
// nothing is sent without the player's opt-in (docs/telemetry-events.md).
// Purchase logic is untouched: a buy tap still goes through StoreService to
// the gateway, which is a fake here.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:emberdelve/data/news.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/tips.dart';
import 'package:emberdelve/game/tour.dart';
import 'package:emberdelve/meta/forge.dart';
import 'package:emberdelve/meta/store_service.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/telemetry/telemetry_service.dart';
import 'package:emberdelve/ui/forge_sheet.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/settings_screen.dart';
import 'package:emberdelve/ui/theme.dart';

import 'forge_unlock_test.dart' show FakeGateway;

Future<void> pumpFor(WidgetTester tester, int ms) async {
  const step = 50;
  for (var t = 0; t < ms; t += step) {
    await tester.pump(const Duration(milliseconds: step));
  }
}

void quietTitle(GameController c) {
  c.meta
    ..tourSeenVersion = tourVersion
    ..tutorialSeen = true
    ..tipsSeen.addAll(ContextTips.all)
    ..lastSeenNewsVersion = currentAppVersion
    ..runsPlayed = 3
    ..difficultyChosen = true;
}

/// Opted-in telemetry with a capturing sink.
Future<List<(String, Map<String, Object>?)>> captureTelemetry() async {
  final events = <(String, Map<String, Object>?)>[];
  final previous = TelemetryService.instance;
  final t = TelemetryService()..firebaseAvailable = true;
  await t.setAnalyticsConsent(true);
  t.analyticsBackend = (name, params) async => events.add((name, params));
  TelemetryService.instance = t;
  addTearDown(() => TelemetryService.instance = previous);
  return events;
}

/// A store that reached Play and knows the price (the only state with a
/// buy button).
Future<FakeGateway> readyStore(GameController c) async {
  final gateway = FakeGateway(
    product: const StoreProductInfo(id: forgeProductId, price: r'$3.99'),
  );
  final store = StoreService(
    gateway: gateway,
    onEntitled: () async => c.meta.forgeUnlocked = true,
    alreadyOwned: () => c.meta.forgeUnlocked,
  );
  await store.init();
  StoreService.instance = store;
  addTearDown(() => StoreService.instance = null);
  return gateway;
}

Map<String, Object>? opened(List<(String, Map<String, Object>?)> events) =>
    events.lastWhere((e) => e.$1 == 'forge_sheet_opened').$2;

Future<void> pumpTitle(WidgetTester tester, GameController c) async {
  tester.view.physicalSize = const Size(412, 915) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
  );
  await pumpFor(tester, 400);
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('difficulty-hard')),
    120,
    scrollable: find.byType(Scrollable).first,
  );
  await pumpFor(tester, 200);
}

Future<void> closeSheet(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('forge-not-now')));
  await tester.tap(find.byKey(const ValueKey('forge-not-now')));
  await pumpFor(tester, 600);
  expect(find.byType(ForgeSheet), findsNothing);
}

void main() {
  testWidgets('locked HARD opens the Forge; a buy tap reaches the store', (
    tester,
  ) async {
    final events = await captureTelemetry();
    final c = GameController();
    quietTitle(c);
    final gateway = await readyStore(c);
    await pumpTitle(tester, c);

    await tester.tap(find.byKey(const ValueKey('difficulty-hard')));
    await pumpFor(tester, 600);
    expect(find.byType(ForgeSheet), findsOneWidget);
    expect(opened(events), {'source': 'title_hard', 'store_state': 'ready'});

    final buy = find.byKey(const ValueKey('forge-buy'));
    await tester.ensureVisible(buy);
    expect(find.text(r'Kindle the Forge — $3.99'), findsOneWidget);
    await tester.tap(buy);
    await pumpFor(tester, 200);
    expect(gateway.calls, contains('buy:$forgeProductId'));
    expect(events.last.$1, 'forge_buy_tapped');
    expect(events.last.$2, {'source': 'title_hard'});
    // Tapping buy grants nothing by itself: only a confirmed purchase does.
    expect(c.meta.forgeUnlocked, isFalse);
    await pumpFor(tester, 800);
  });

  testWidgets('the named-lock line opens the Forge it names', (tester) async {
    final events = await captureTelemetry();
    final c = GameController();
    quietTitle(c);
    await pumpTitle(tester, c);

    final hint = find.byKey(const ValueKey('forge-hint'));
    expect(hint, findsOneWidget);
    expect(
      find.text('The Ember Forge opens HARD and Ascension.'),
      findsOneWidget,
    );
    await tester.tap(hint);
    await pumpFor(tester, 600);
    expect(find.byType(ForgeSheet), findsOneWidget);
    // No store wired (sideload / tests): the sheet says so honestly, and the
    // event records that the player met no buy button.
    expect(opened(events), {
      'source': 'title_hint',
      'store_state': 'unavailable',
    });
    expect(find.byKey(const ValueKey('forge-buy')), findsNothing);
    await closeSheet(tester);
    await pumpFor(tester, 800);
  });

  testWidgets('Settings opens the Forge for a free profile, not an owner', (
    tester,
  ) async {
    final events = await captureTelemetry();
    final c = GameController();
    quietTitle(c);
    await readyStore(c);
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEmberTheme(),
        home: SettingsScreen(controller: c),
      ),
    );
    await pumpFor(tester, 400);
    final open = find.byKey(const ValueKey('settings-forge-open'));
    await tester.scrollUntilVisible(
      open,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await pumpFor(tester, 200);
    // Restore stays beside it.
    expect(find.byKey(const ValueKey('settings-restore')), findsOneWidget);
    await tester.tap(open);
    await pumpFor(tester, 600);
    expect(find.byType(ForgeSheet), findsOneWidget);
    expect(opened(events), {'source': 'settings', 'store_state': 'ready'});
    expect(find.byKey(const ValueKey('forge-buy')), findsOneWidget);
    await closeSheet(tester);

    // An owner sees neither button.
    c.meta.forgeUnlocked = true;
    StoreService.instance!.tick.value++;
    await pumpFor(tester, 400);
    expect(open, findsNothing);
    expect(find.byKey(const ValueKey('settings-restore')), findsNothing);
    await pumpFor(tester, 800);
  });

  testWidgets('Settings without the game offers Restore alone, as before', (
    tester,
  ) async {
    final c = GameController();
    await readyStore(c);
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: const SettingsScreen()),
    );
    await pumpFor(tester, 400);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-restore')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const ValueKey('settings-forge-open')), findsNothing);
    await pumpFor(tester, 800);
  });

  testWidgets('a won run shows the victory panel and it opens the Forge', (
    tester,
  ) async {
    final events = await captureTelemetry();
    final c = GameController();
    quietTitle(c);
    await readyStore(c);
    c.startRun(character: 'kindler', seed: 1, difficulty: 'easy');
    var guard = 0;
    while (guard++ < 600 && c.phase != 'run_won' && c.phase != 'run_lost') {
      final cmd = botCmd(c.sim!);
      if (cmd == null) break;
      c.apply(cmd);
    }
    expect(c.phase, 'run_won', reason: 'seed 1 on easy is a bot win');
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
    );
    await pumpFor(tester, 1500);
    final cta = find.byKey(const ValueKey('forge-victory-cta'));
    await tester.scrollUntilVisible(
      cta,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await pumpFor(tester, 300);
    await tester.tap(cta);
    await pumpFor(tester, 600);
    expect(find.byType(ForgeSheet), findsOneWidget);
    expect(opened(events), {'source': 'victory', 'store_state': 'ready'});
    await closeSheet(tester);
    await pumpFor(tester, 1500);
  });

  test('every source tag is snake_case and distinct', () {
    const all = [
      ForgeSource.titleHard,
      ForgeSource.titleHint,
      ForgeSource.characterAscension,
      ForgeSource.victory,
      ForgeSource.settings,
      ForgeSource.other,
    ];
    expect(all.toSet().length, all.length);
    for (final s in all) {
      expect(RegExp(r'^[a-z]+(_[a-z]+)*$').hasMatch(s), isTrue, reason: s);
    }
  });
}
