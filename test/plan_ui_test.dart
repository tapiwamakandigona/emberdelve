import 'package:emberdelve/game/tips.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:emberdelve/data/tracks.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/tour.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/widgets.dart';
import 'package:emberdelve/ui/theme.dart';
import 'held_hand_test.dart' show walkToFight, pumpFor;

void main() {
  for (final size in const [Size(320, 568), Size(390, 780)]) {
    testWidgets(
      'tray stays live and plan edits cancel without consuming a die at $size',
      (tester) async {
        tester.view.physicalSize = size * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final c = GameController();
        // walkToFight takes the map exit directly. Model the map lesson already read.
        c.meta.tipsSeen.add(ContextTips.whatsADelve);
        c.meta.heardTracks.addAll([for (final t in gramophoneTracks) t.key]);
        await tester.pumpWidget(
          MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)),
        );
        expect(await walkToFight(tester, c), isTrue);
        await pumpFor(tester, 500);
        await tester.tap(find.text('Roll'));
        await pumpFor(tester, 900);
        expect(c.tour.active, TourBeats.pick);
        final die = find.byType(DieChip).first;
        await tester.tap(die);
        await pumpFor(tester, 350);
        expect(c.tour.active, TourBeats.spend);
        expect(
          tester.getRect(find.text('SPEND IT')).overlaps(tester.getRect(die)),
          isFalse,
        );
        await tester.tap(find.text('SKIP'));
        await pumpFor(tester, 500);
        expect(c.tipDirector.active, ContextTips.rollSpend);
        await tester.tap(find.byKey(const Key('tip-card')));
        await pumpFor(tester, 500);
        final before = c.sim!.snapshot();
        await tester.tap(find.byKey(const ValueKey('battle-plan')));
        await pumpFor(tester, 500);
        final hit = find.byKey(const ValueKey('plan-1-attack'));
        await tester.ensureVisible(hit);
        await tester.tap(hit);
        await pumpFor(tester, 250);
        expect(find.text('Play 1 move'), findsOneWidget);
        final close = find.byTooltip('Cancel plan');
        await tester.ensureVisible(close);
        await tester.tap(close);
        await pumpFor(tester, 600);
        expect(find.text('Battle plan'), findsNothing);
        expect(c.sim!.snapshot(), before);
      },
    );
  }
}
