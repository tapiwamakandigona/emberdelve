// End turn asks once more while dice are unspent (tap_guard.dart). Tests that
// end a turn with dice in hand go through both taps.
import 'package:emberdelve/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> tapEndTurn(WidgetTester tester) async {
  final guard = find.byKey(const ValueKey('end-turn-early'));
  if (guard.evaluate().isEmpty) {
    await tester.tap(
      find.byWidgetPredicate((w) => w is EmberButton && w.label == 'End turn'),
    );
    return;
  }
  await tester.tap(guard);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.tap(guard);
}
