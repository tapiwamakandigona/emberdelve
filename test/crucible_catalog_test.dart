import 'package:emberdelve/data/crucible_catalog.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/sim/crucible_levels.dart' as original;
import 'package:emberdelve/ui/motion.dart';
import 'package:emberdelve/ui/screens/tavern_hub_screen.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => Motion.instance.reset());

  test('catalog preserves old routes and adds three unique playable routes', () {
    expect(crucibleLevels.length, 6);
    expect(crucibleLevels.take(3), original.crucibleLevels);
    expect(crucibleLevels.map((l) => l.id).toSet().length, 6);
    expect(crucibleLevels.map((l) => l.seed).toSet().length, 6);
    expect(crucibleById(null), isNull);
    expect(crucibleById('unknown'), isNull);
    for (final level in crucibleLevels) {
      expect(crucibleById(level.id), same(level));
      expect(level.seed, greaterThan(0));
      expect(['easy', 'normal'], contains(level.difficulty));
      expect(level.bonusEmbers, greaterThan(0));
    }
  });

  test('new routes launch through existing controller with correct settings', () {
    final c = GameController();
    addTearDown(c.dispose);
    for (final level in crucibleLevels.skip(3)) {
      c.startCrucibleLevel(level);
      expect(c.activeCrucibleId, level.id);
      expect(c.sim, isNotNull);
      expect(c.sim!.map!['layers'], level.shortRoad ? 6 : 9);
    }
  });

  for (final width in [320.0, 412.0]) {
    testWidgets('Crucible progress and all six cards fit ${width}px', (tester) async {
      tester.view.physicalSize = Size(width, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Motion.instance.update(setting: 'off');
      final c = GameController();
      c.meta.clearedCrucibles.addAll(['magma_foundry', 'glassway', 'unknown']);
      await tester.pumpWidget(MaterialApp(
        theme: buildEmberTheme(),
        home: TavernHubScreen(c, initialTab: 2),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('2 / 6 routes cleared'), findsOneWidget);
      for (final level in crucibleLevels) {
        expect(find.byKey(ValueKey('crucible-${level.id}')), findsOneWidget);
        await tester.ensureVisible(find.byKey(ValueKey('enter-${level.id}')));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      expect(find.text('Replay The Glassway'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });
  }
}
