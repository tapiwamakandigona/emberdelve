// The folded dice tray (short phones, large text, fat pools): the "+N" pill
// is a control, and a page of spent dice never hides an open one.
//
// Found by tool/play_session_test.dart at 320x568 with 1.3x text (seed
// 1842571559): five dice spent on screen, the sixth folded away behind a "+1"
// pill that ignored taps, End turn lit up. Nothing in lib/sim is touched.
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/l10n/strings.dart';
import 'package:emberdelve/ui/motion.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:emberdelve/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'kill_readout_test.dart' show button, makeController;

const _pill = ValueKey('tray-fold-pill');

Finder _die(int i) => find.byType(DieChip).at(i - 1);
bool _onScreen(int i) => _die(i).hitTestable().evaluate().isNotEmpty;

Future<void> _pump(WidgetTester t, int ms) async {
  for (var e = 0; e < ms; e += 40) {
    await t.pump(const Duration(milliseconds: 40));
  }
}

Future<GameController> _fight(
  WidgetTester t, {
  Size size = const Size(320, 568),
  int dice = 6,
  int seed = 1,
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final c = makeController();
  await t.pumpWidget(MaterialApp(theme: buildEmberTheme(), home: GameRoot(c)));
  c.startRun(character: 'kindler', boons: true, seed: seed, difficulty: 'easy');
  c.apply({'type': 'choose_boon', 'index': 0});
  if (dice > 0) {
    c.sim!.player['dice'] = <String>[for (var i = 0; i < dice; i++) 'd6'];
  }
  c.apply({'type': 'choose_node', 'node': 2});
  await _pump(t, 2600);
  await t.tap(button('Roll'));
  await _pump(t, 1200);
  return c;
}

Future<void> _block(WidgetTester t, int i) async {
  await t.tap(_die(i));
  await _pump(t, 120);
  await t.tap(button('Block'));
  await _pump(t, 700);
}

void main() {
  testWidgets('tapping the pill shows the folded die, then the first page', (
    t,
  ) async {
    await _fight(t);
    expect(_onScreen(6), isFalse, reason: 'the sixth die starts folded');
    expect(
      find.descendant(of: find.byKey(_pill), matching: find.text('+1')),
      findsOneWidget,
    );
    await t.tap(find.byKey(_pill));
    await _pump(t, 400);
    expect(_onScreen(6), isTrue);
    expect(_onScreen(1), isFalse);
    expect(
      find.descendant(of: find.byKey(_pill), matching: find.text('+5')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.keyboard_arrow_up), findsOneWidget);
    await t.tap(find.byKey(_pill));
    await _pump(t, 400);
    expect(_onScreen(1), isTrue);
    await _pump(t, 3000);
  });

  testWidgets('the pill is a labelled button for a screen reader', (t) async {
    final semantics = t.ensureSemantics();
    await _fight(t);
    final node = t.getSemantics(
      find.bySemanticsLabel('1 more die below, show it'),
    );
    expect(node, isSemantics(isButton: true, hasTapAction: true));
    t.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: t.view.viewId,
        nodeId: node.id,
      ),
    );
    await _pump(t, 400);
    expect(_onScreen(6), isTrue);
    await _pump(t, 3000);
    semantics.dispose();
  });

  for (final reduced in const [false, true]) {
    testWidgets('spending the last die on screen turns to the open one'
        '${reduced ? ' (reduced motion)' : ''}', (t) async {
      addTearDown(() => Motion.instance.update(setting: 'off'));
      Motion.instance.update(setting: reduced ? 'on' : 'off');
      final c = await _fight(t);
      for (var i = 1; i <= 4; i++) {
        await _block(t, i);
      }
      expect(_onScreen(6), isFalse, reason: 'die 5 is still open here');
      await _block(t, 5);
      expect(_onScreen(6), isTrue);
      await _block(t, 6);
      expect((c.sim!.player['assigned'] as Map).length, 6);

      // The next throw starts at die 1 again.
      await t.tap(button('End turn'));
      await _pump(t, 3000);
      await t.tap(button('Roll'));
      await _pump(t, 1200);
      expect(_onScreen(1), isTrue);
      await _pump(t, 3000);
    });
  }

  testWidgets('an attack turns the page too', (t) async {
    final c = await _fight(t);
    c.sim!.enemy!['hp'] = c.sim!.enemy!['max_hp'] = 500;
    for (var i = 1; i <= 4; i++) {
      await _block(t, i);
    }
    await t.tap(_die(5));
    await _pump(t, 120);
    await t.tap(button('Attack'));
    await _pump(t, 1500);
    expect(_onScreen(6), isTrue);
    await _pump(t, 3000);
  });

  // GPT-6.3 Astra critique: unfolding and folding again (rotation, split
  // screen) put two scroll views on one controller and lost the pill.
  testWidgets('the tray survives unfolding and folding again', (t) async {
    for (final dice in const [7, 12, 16]) {
      await _fight(t, dice: dice);
      for (final size in const [Size(400, 800), Size(320, 568)]) {
        t.view.physicalSize = size * 2;
        await _pump(t, 400);
        expect(t.takeException(), isNull, reason: '$dice dice at $size');
      }
      await t.tap(find.byKey(_pill));
      await _pump(t, 400);
      expect(_onScreen(6), isTrue, reason: '$dice dice');
      await _pump(t, 3000);
      await t.pumpWidget(const SizedBox());
    }
  });

  // Same critique: a slow half-row drag rested between rows, and the pill
  // then jumped over dice 6-10.
  testWidgets('a half-row drag settles on a whole row', (t) async {
    await _fight(t, dice: 12);
    final drag = await t.startGesture(t.getCenter(_die(3)));
    await drag.moveBy(const Offset(0, -20));
    await _pump(t, 120);
    await drag.moveBy(const Offset(0, -34));
    await _pump(t, 500);
    await drag.up();
    await _pump(t, 900);
    expect(_onScreen(1) || _onScreen(6), isTrue);
    await _pump(t, 3000);
  });

  // Critique round 2: the default spring swallowed taps for about 500 ms.
  for (final reduced in const [false, true]) {
    testWidgets('a die takes a tap within 400 ms of a drag or a fling'
        '${reduced ? ' (reduced motion)' : ''}', (t) async {
      addTearDown(() => Motion.instance.update(setting: 'off'));
      Motion.instance.update(setting: reduced ? 'on' : 'off');
      await _fight(t, dice: 12);
      final drag = await t.startGesture(t.getCenter(_die(3)));
      await drag.moveBy(const Offset(0, -20));
      await _pump(t, 120);
      await drag.moveBy(const Offset(0, -36));
      await _pump(t, 500);
      await drag.up();
      await _pump(t, 360);
      final die = _onScreen(6) ? 6 : 1;
      await t.tap(_die(die));
      await _pump(t, 120);
      expect(button('Attack'), findsOneWidget, reason: 'die $die selected');
      await t.tap(_die(die));
      await _pump(t, 400);

      await t.fling(_die(die), const Offset(0, -60), 1500);
      await _pump(t, 360);
      final open = [
        for (var i = 1; i <= 12; i++)
          if (_onScreen(i)) i,
      ];
      expect(open, isNotEmpty);
      await t.tap(_die(open.first));
      await _pump(t, 120);
      expect(button('Attack'), findsOneWidget, reason: 'after a fling');
      await _pump(t, 3000);
    });
  }

  testWidgets('the pill pages through every row in order', (t) async {
    await _fight(t, dice: 16);
    final seen = <int>[
      for (var i = 1; i <= 16; i++)
        if (_onScreen(i)) i,
    ];
    while (find.byIcon(Icons.keyboard_arrow_down).evaluate().isNotEmpty) {
      await t.tap(find.byKey(_pill));
      await _pump(t, 400);
      seen.addAll([
        for (var i = 1; i <= 16; i++)
          if (_onScreen(i)) i,
      ]);
    }
    expect(seen, [for (var i = 1; i <= 16; i++) i]);
    await _pump(t, 3000);
  });

  // A straight pays its free reroll on the NEXT turn. The tray badge used to
  // read "FREE REROLL" above a reroll button that still charged a pip.
  testWidgets('the straight badge says when the free reroll comes', (t) async {
    final c = await _fight(t, size: const Size(360, 800), dice: 0, seed: 6);
    expect(find.text('STRAIGHT · FREE REROLL NEXT TURN'), findsOneWidget);
    expect(c.sim!.player['free_reroll'], isFalse);
    expect(button('Risky reroll · new face −1'), findsOneWidget);
    await t.tap(button('End turn'));
    await _pump(t, 3000);
    expect(c.sim!.player['free_reroll'], isTrue);
    await _pump(t, 3000);
  });

  test('every translated badge says next turn', () {
    const key = 'STRAIGHT · FREE REROLL NEXT TURN';
    for (final MapEntry(key: lang, value: words) in const {
      'fr': 'PROCHAIN TOUR',
      'es': 'PRÓX. TURNO',
      'pt': 'PRÓX. TURNO',
      'ko': '다음 턴',
    }.entries) {
      expect(translated(key, lang), contains(words));
    }
  });
}
