// Real in-game screens for the store listing. 1080x1920 (9:16), device
// pixel ratio 2.7, so 400x711 logical. Run:
//   STORE_OUT=dir flutter test tool/store_shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/tips.dart';
import 'package:emberdelve/game/tour.dart';
import 'package:emberdelve/data/enemies.dart';
import 'package:emberdelve/sim/tactician.dart';
import 'package:emberdelve/ui/motion.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/sprites.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:emberdelve/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final env = Platform.environment;
final out = env['STORE_OUT'] ?? 'build/store';
final root = GlobalKey();
final dims = (env['STORE_SIZE'] ?? '1080x1920x2.7').split('x').map(double.parse).toList();

Future<void> settle(WidgetTester t, [int ms = 1600]) async {
  for (var i = 0; i < ms; i += 40) {
    await t.pump(const Duration(milliseconds: 40));
  }
  for (var i = 0; i < 4; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 40));
  }
}

Future<void> snap(WidgetTester t, String name) async {
  final b = root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await b.toImage(pixelRatio: dims[2]);
    final by = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(by!.buffer.asUint8List());
    img.dispose();
  });
}

Future<GameController> open(WidgetTester t) async {
  t.view.physicalSize = Size(dims[0], dims[1]);
  t.view.devicePixelRatio = dims[2];
  addTearDown(t.view.reset);
  final c = GameController(saveDirOverride: Directory.systemTemp.createTempSync().path);
  c.meta
    ..tutorialSeen = true
    ..tourSeenVersion = 9999
    ..runsPlayed = 14
    ..runsWon = 5
    ..embers = 640;
  c.meta.tipsSeen.addAll([...ContextTips.all, 'badge_charge', 'badge_counter', 'badge_attack_block', 'badge_stagger']);
  c.meta.heardTracks.addAll(['map', 'combat', 'boss_combat', 'map_deep', 'combat_elite', 'nadir_map', 'nadir_combat', 'nadir_boss', 'nadir_ending', 'victory', 'defeat']);
  c.meta.enemyMet.addAll({for (final e in enemiesOrder) e: 1});
  c.tour = TourDirector(seenVersion: 9999);
  await t.pumpWidget(RepaintBoundary(
    key: root,
    child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildEmberTheme(), home: GameRoot(c)),
  ));
  await t.runAsync(() async {
    await warmSpriteSheets();
    final ctx = root.currentContext!;
    for (final f in Directory('assets/images').listSync(recursive: true).whereType<File>()) {
      if ((f.path.endsWith('.png') || f.path.endsWith('.webp')) && ctx.mounted) {
        await precacheImage(AssetImage(f.path), ctx, onError: (_, _) {});
      }
    }
  });
  await settle(t);
  return c;
}

Future<void> loadFonts() async {
  for (final p in [
    ('Cinzel', 'assets/fonts/Cinzel-Variable.ttf'),
    ('Inter', 'assets/fonts/Inter-Regular.ttf'),
    ('MaterialIcons', '${env['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
  ]) {
    await (FontLoader(p.$1)..addFont(Future.value(ByteData.sublistView(File(p.$2).readAsBytesSync())))).load();
  }
}

void main() {
  setUpAll(loadFonts);
  final seeds = (env['STORE_SEEDS'] ?? '11').split(',').map(int.parse);
  for (final seed in seeds) {
    for (final deep in [false, true]) {
      testWidgets('$seed $deep', (t) async {
        Motion.instance.update(setting: 'off');
        final c = await open(t);
        final p = '${deep ? 'd' : 'c'}${seed}_';
        if (deep) {
          c.meta.runsWon = 5;
          c.meta.bountyStats.addAll({'memory_1': 1, 'deep_fathom': 1, 'deep_runs': 4});
          c.debugNextRunSeed = seed;
          c.startEternal(character: 'warden');
        } else {
          await snap(t, '${p}title');
          c.debugNextRunSeed = seed;
          c.startRun(character: env['STORE_WHO'] ?? 'kindler', boons: true, difficulty: 'easy');
          if (env['STORE_WILD'] == '1') c.selectOath(c.hunt!.relic, wild: true);
          await settle(t, 1800);
          await snap(t, '${p}boon');
        }
        final brain = Tactician();
        final seen = <String, int>{};
        Future<void> shot(String k, [int ms = 2400]) async {
          final n = seen[k] = (seen[k] ?? 0) + 1;
          if (n > 3) return;
          await settle(t, ms);
          if (c.phase == 'player_turn') {
            // A die in hand, so the odds and verbs are lit as they are in play.
            final dice = t.widgetList<DieChip>(find.byType(DieChip)).toList();
            var best = -1;
            for (var i = 0; i < dice.length; i++) {
              if (dice[i].value == null || dice[i].dieId.contains('ward') || dice[i].dieId.contains('aegis')) continue;
              if (best < 0 || dice[i].value! > dice[best].value!) best = i;
            }
            if (best >= 0) {
              await t.tap(find.byWidget(dice[best]), warnIfMissed: false);
              await settle(t, 500);
            }
          }
          await snap(t, '$p$k$n');
          if (env['STORE_PLAN'] == '1' && k.startsWith('boss') && n == 1) {
            await t.tap(find.byKey(const ValueKey('battle-plan')));
            await settle(t, 700);
            for (final x in ['Hit ', 'Block ', 'Hit ']) {
              final f = find.textContaining(x);
              if (f.evaluate().isNotEmpty) await t.tap(f.first, warnIfMissed: false);
              await settle(t, 200);
            }
            await snap(t, '${p}plan');
            await t.tap(find.byIcon(Icons.close));
            await settle(t, 600);
          }
        }

        for (var i = 0; i < 900; i++) {
          final cmd = brain.next(c.sim!);
          if (cmd == null) break;
          c.apply(cmd);
          final foe = c.sim!.enemy;
          if (c.phase == 'player_turn' && foe != null) {
            final kind = foe['boss'] == true ? 'boss' : foe['elite'] == true ? 'elite' : 'fight';
            if (cmd['type'] == 'roll') await shot('${kind}_${foe['id']}');
          } else if (c.phase == 'map') {
            await shot('map');
          } else if (c.phase != null) {
            await shot('${c.phase}${c.phase == 'event' ? '_${c.state!['event']}' : ''}');
          }
        }
      });
    }
  }
}
