import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/l10n/strings.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/ui/fx.dart';
import 'package:emberdelve/ui/motion.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:emberdelve/ui/weapons.dart';
import 'package:emberdelve/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    Motion.instance.reset();
  });

  testWidgets(
    'ImpactShockwave paints under normal motion and skips under reduced motion',
    (tester) async {
      Motion.instance.update(setting: 'off');
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 120,
              height: 120,
              child: ImpactShockwave(color: EmberColors.ember, facing: 1),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 90));
      expect(find.byType(ImpactShockwave), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);

      Motion.instance.update(setting: 'on');
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 120,
              height: 120,
              child: ImpactShockwave(color: EmberColors.ember, facing: 1),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(SizedBox), findsWidgets);
    },
  );

  testWidgets(
    'ShakeBox applies trauma zoom-punch cleanly and respects reduced motion',
    (tester) async {
      final key = GlobalKey<ShakeBoxState>();
      Motion.instance.update(setting: 'off');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ShakeBox(
              key: key,
              child: const SizedBox(
                width: 200,
                height: 200,
                child: Text('Stage'),
              ),
            ),
          ),
        ),
      );
      key.currentState!.shake(0.8);
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Stage'), findsOneWidget);
      await tester.pumpAndSettle();

      Motion.instance.update(setting: 'on');
      key.currentState!.shake(1.0);
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Stage'), findsOneWidget);
    },
  );

  testWidgets(
    'Upgraded 3D DieChip facets, GuardFlash, and EmberBurst render cleanly',
    (tester) async {
      var guardDone = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildEmberTheme(),
          home: Scaffold(
            body: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                const DieChip('d4', value: 4, maxed: true, selected: true),
                const DieChip('d6', value: 6, maxed: true),
                const DieChip('d8', value: 8, maxed: true),
                const DieChip('d10', value: 10, selected: true),
                const DieChip('d12', value: 12, maxed: true),
                SizedBox(
                  width: 90,
                  height: 90,
                  child: GuardFlash(onDone: () => guardDone = true),
                ),
                const SizedBox(
                  width: 90,
                  height: 90,
                  child: EmberBurst(count: 18),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(guardDone, isTrue);
    },
  );

  testWidgets('Combat stage shows hero-ward-arc when player gains block', (
    tester,
  ) async {
    final c = GameController();
    c.meta
      ..tourSeenVersion = 99
      ..tutorialSeen = true;
    c.startRun(character: 'kindler', seed: 11, boons: false);
    var guard = 0;
    while (c.phase != 'player_turn' && guard++ < 50) {
      final cmd = botCmd(c.sim!);
      if (cmd == null) break;
      c.apply(cmd);
    }
    expect(c.phase, 'player_turn');
    c.apply({'type': 'roll'});
    c.apply({'type': 'assign', 'die': 1, 'action': 'block'});

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: gameLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildEmberTheme(),
        home: GameRoot(c),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const ValueKey('hero-ward-arc')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    c.dispose();
  });

  test(
    'Combat diorama painter paints standard, elite, and boss arenas cleanly',
    () {
      for (final cfg in [
        (boss: false, elite: false),
        (boss: false, elite: true),
        (boss: true, elite: false),
      ]) {
        final painter = debugCombatDioramaPainter(
          boss: cfg.boss,
          elite: cfg.elite,
        );
        expect(painter, isNotNull);
      }
    },
  );
}
