// tool/tray_fold_visual_test.dart — plates for the folded dice tray and the
// straight badge (tool/, NOT in CI). Run:
//   flutter test tool/tray_fold_visual_test.dart
// Output: build/tray_fold/*.png, plus each badge's drawn scale (1.0 = 11 sp).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emberdelve/l10n/strings.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:emberdelve/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/kill_readout_test.dart' show button, makeController;
import 'play_session_test.dart' show loadRealFonts, precacheAllImages;

final _root = GlobalKey();

Future<void> _pump(WidgetTester t, int ms) async {
  for (var e = 0; e < ms; e += 40) {
    await t.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _shot(WidgetTester t, String name) async {
  final b = _root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final image = await b.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/tray_fold/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _open(
  WidgetTester t, {
  required Size size,
  required int seed,
  String lang = 'en',
  double text = 1,
  int dice = 0,
}) async {
  await loadRealFonts();
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final c = makeController();
  await t.pumpWidget(
    RepaintBoundary(
      key: _root,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildEmberTheme(),
        locale: GameLanguage.localeFor(lang),
        supportedLocales: gameLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: GameRoot(c),
      ),
    ),
  );
  await precacheAllImages(t);
  c.startRun(character: 'kindler', boons: true, seed: seed, difficulty: 'easy');
  c.apply({'type': 'choose_boon', 'index': 0});
  if (dice > 0) {
    c.sim!.player['dice'] = <String>[for (var i = 0; i < dice; i++) 'd6'];
  }
  c.apply({'type': 'choose_node', 'node': 2});
  await _pump(t, 2600);
  final roll = find.byWidgetPredicate((w) => w is EmberButton && w.primary);
  await t.tap(roll.last);
  await _pump(t, 3600);
}

void main() {
  testWidgets('folded tray, five dice spent', (t) async {
    await _open(t, size: const Size(320, 568), text: 1.3, dice: 6, seed: 1);
    for (var i = 0; i < 5; i++) {
      await t.tap(find.byType(DieChip).at(i));
      await _pump(t, 120);
      await t.tap(button('Block'));
      await _pump(t, 700);
    }
    await _pump(t, 2600);
    await _shot(t, 'spent_320');
  });
  for (final lang in const ['en', 'fr', 'es', 'pt', 'ko']) {
    testWidgets('straight badge $lang', (t) async {
      await _open(t, size: const Size(360, 800), seed: 6, lang: lang);
      final label = find
          .descendant(
            of: find.byKey(const ValueKey('tray-synergy-banner')),
            matching: find.byType(FittedBox),
          )
          .first;
      final box = t.renderObject<RenderFittedBox>(label);
      debugPrint(
        '$lang badge scale '
        '${(box.size.width / box.child!.size.width).toStringAsFixed(2)}',
      );
      await _shot(t, 'badge_$lang');
      await _pump(t, 2000);
    });
  }
}
