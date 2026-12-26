// Plays the real game through GameRoot with store fonts and writes a plate
// per screen. PLATES_OUT chooses the folder, PLATES_SIZE is WxH, PLATES_SCALE
// is text scale. Run: flutter test tool/plates_test.dart
import 'dart:io';
import 'dart:ui' as ui;
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/hunt.dart';
import 'package:emberdelve/game/tips.dart';
import 'package:emberdelve/game/tour.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/tactician.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/motion.dart';
import 'package:emberdelve/ui/sprites.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final env = Platform.environment;
final out = env['PLATES_OUT'] ?? 'build/plates';
final root = GlobalKey();

Future<void> fonts() async {
  for (final p in [
    ('Cinzel', 'assets/fonts/Cinzel-Variable.ttf'),
    ('Inter', 'assets/fonts/Inter-Regular.ttf'),
    ('MaterialIcons',
        '${env['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
  ]) {
    await (FontLoader(p.$1)
          ..addFont(Future.value(
              ByteData.sublistView(File(p.$2).readAsBytesSync()))))
        .load();
  }
}

Future<void> settle(WidgetTester t, [int ms = 1600]) async {
  for (var i = 0; i < ms; i += 40) {
    await t.pump(const Duration(milliseconds: 40));
  }
  // Let real image decodes land, then draw them.
  for (var i = 0; i < 4; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 70)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

Future<void> warm(WidgetTester t) async {
  await t.runAsync(() async {
    await warmSpriteSheets();
    final ctx = root.currentContext!;
    for (final d in ['assets/images']) {
      for (final f in Directory(d).listSync(recursive: true).whereType<File>()) {
        if (f.path.endsWith('.png') || f.path.endsWith('.webp')) {
          if (!ctx.mounted) return;
          await precacheImage(AssetImage(f.path), ctx, onError: (_, _) {});
        }
      }
    }
  });
}

Future<void> snap(WidgetTester t, String name) async {
  final b = root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await b.toImage(pixelRatio: 2);
    final by = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(by!.buffer.asUint8List());
    img.dispose();
  });
}

Future<GameController> open(WidgetTester t) async {
  final s = (env['PLATES_SIZE'] ?? '390x780').split('x').map(double.parse).toList();
  t.view.physicalSize = Size(s[0] * 2, s[1] * 2);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final c = GameController(saveDirOverride: Directory.systemTemp.createTempSync().path);
  c.meta
    ..tutorialSeen = true
    ..tourSeenVersion = 9999
    ..runsPlayed = 3
    ..runsWon = 1;
  c.meta.tipsSeen.addAll([...ContextTips.all, 'badge_charge', 'badge_counter', 'badge_attack_block', 'badge_stagger']);
  c.tour = TourDirector(seenVersion: 9999);
  await t.pumpWidget(RepaintBoundary(
    key: root,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildEmberTheme(),
      builder: (x, ch) => MediaQuery(
        data: MediaQuery.of(x).copyWith(
            textScaler: TextScaler.linear(double.parse(env['PLATES_SCALE'] ?? '1'))),
        child: ch!,
      ),
      home: GameRoot(c),
    ),
  ));
  await warm(t);
  await settle(t);
  return c;
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.tap(find.byKey(ValueKey(key)));
}

void main() {
  setUpAll(fonts);
  testWidgets('campaign', (t) async {
    Motion.instance.update(setting: 'off');
    final c = await open(t);
    await snap(t, '01_title');
    final seen = <String>{};
    var n = 2;
    Future<void> shot(String k) async {
      if (!seen.add(k)) return;
      await settle(t, 2200);
      await snap(t, '${'${n++}'.padLeft(2, '0')}_$k');
    }

    c.debugNextRunSeed = 48;
    c.startRun(character: 'warden', boons: true, difficulty: 'normal');
    c.selectOath(Oath.moth, wild: env['PLATES_WILD'] == '1');
    await shot('boon');
    for (var i = 0; i < 900; i++) {
      final cmd = botCmd(c.sim!);
      if (cmd == null) break;
      c.apply(cmd);
      if (c.phase == 'player_turn') {
        final layer = ((c.sim!.map!['nodes'] as Map)['${c.sim!.map!['position']}'] as Map)['layer'];
        final k = c.sim!.enemy!['boss'] == true ? 'fight_boss' : 'fight_f$layer';
        if (cmd['type'] == 'choose_node') await shot(k);
        if (cmd['type'] == 'roll') await shot('${k}_rolled');
      } else {
        await shot(c.phase!);
      }
    }
    await settle(t, 3000);
    await snap(t, '90_end');
  });
  testWidgets('descent', (t) async {
    Motion.instance.update(setting: 'off');
    final c = await open(t);
    c.meta.bountyStats.addAll({'memory_1': 1, 'deep_fathom': 1, 'deep_runs': 4, 'sounder': 1});
    for (final id in ['bell_mites', 'ysmere', 'weighmaster']) {
      c.meta.enemyMet[id] = 2;
      c.meta.enemyFelled[id] = 1;
    }
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    c.notifyListeners();
    await settle(t);
    await snap(t, 'd01_title');
    await t.ensureVisible(find.byKey(const ValueKey('eternal-entry')));
    await t.pump();
    await tapKey(t, 'eternal-entry');
    await settle(t);
    await snap(t, 'd02_descent');
    c.debugNextRunSeed = int.parse(env['PLATES_SEED'] ?? '7919');
    await tapKey(t, 'start-eternal');
    await settle(t);
    await snap(t, 'd03_boon');
    final seen = <String>{};
    var n = 4;
    Future<void> shot(String k) async {
      if (!seen.add(k)) return;
      await settle(t, 2400);
      await snap(t, 'd${'${n++}'.padLeft(2, '0')}_$k');
    }

    final brain = Tactician();
    var kept = false;
    for (var i = 0; i < 1200; i++) {
      final cmd = brain.next(c.sim!);
      if (cmd == null) break;
      final before = c.sim!.enemy?['act'];
      c.apply(cmd);
      final foe = c.sim!.enemy;
      if (c.phase == 'player_turn' && foe != null) {
        if (cmd['type'] == 'choose_node') await shot('${foe['id']}');
        if (cmd['type'] == 'keep' && !kept) {
          kept = true;
          await shot('kept');
        }
        if (cmd['type'] == 'roll' && ((c.sim!.player['echo'] as Map?) ?? {}).isNotEmpty) {
          await shot('echo');
        }
        if (before != null && before != foe['act']) await shot('act_${foe['act_no']}');
      } else {
        await shot(c.phase!);
      }
    }
    await settle(t, 3000);
    await snap(t, 'd90_end');
    if (c.phase == 'run_won') {
      c.chooseEnding('carry');
      await settle(t);
      await snap(t, 'd91_ending');
    }
  });
  testWidgets('sheets', (t) async {
    Motion.instance.update(setting: 'off');
    final c = await open(t);
    c.debugNextRunSeed = 73;
    c.startRun(character: 'gambler', boons: true, difficulty: 'normal');
    c.selectOath(Oath.fang, wild: true);
    c.apply({'type': 'choose_boon', 'index': 1});
    final map = c.sim!.map!;
    map['position'] = ((map['edges'] as Map).entries
        .firstWhere((e) => (e.value as List).contains(map['boss'])).key as String)
        .let(int.parse);
    c.apply({'type': 'choose_node', 'node': map['boss']});
    await settle(t, 2400);
    await snap(t, 'w01_boss');
    c.apply({'type': 'roll'});
    await settle(t, 2400);
    await tapKey(t, 'battle-plan');
    await settle(t);
    await t.tap(find.textContaining('Hit ').first);
    await settle(t, 400);
    await snap(t, 'w02_plan');
    await t.tap(find.byIcon(Icons.close));
    await settle(t);
    await tapKey(t, 'foe-notes');
    await settle(t);
    await snap(t, 'w03_journal');
    await tapKey(t, 'close-foe');
    c.sim!.player['hp'] = 500;
    c.apply({'type': 'end_turn'});
    await settle(t, 2400);
    await snap(t, 'w04_turn2');
    c.endToTitle();
    c.debugNextRunSeed = 5;
    c.startEternal(character: 'warden');
    c.apply({'type': 'choose_boon', 'index': 1});
    final m2 = c.sim!.map!;
    c.apply({'type': 'choose_node', 'node': ((m2['edges'] as Map)['1'] as List).first});
    if (c.phase != 'player_turn') return;
    c.apply({'type': 'roll'});
    c.apply({'type': 'keep', 'die': 1});
    await settle(t, 2600);
    await snap(t, 'w05_keep');
    await tapKey(t, 'battle-plan');
    await settle(t);
    await snap(t, 'w06_keepplan');
  });
}

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
