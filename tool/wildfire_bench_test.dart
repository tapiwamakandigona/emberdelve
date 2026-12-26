// Repeats docs/wildfire/crown's automated sample: Normal seeds 65-96, Gambler
// with Glass Fang, Runesmith and Warden with Cinder Moth, greedy bot, 1,000
// commands at most. Run: flutter test tool/wildfire_bench_test.dart
import 'dart:io';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/hunt.dart';
import 'package:emberdelve/meta/meta.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('sample', () {
    MetaStore.dirOverride = Directory.systemTemp.createTempSync().path;
    for (final wild in [true, false]) {
      for (final (who, oath) in [
        ('gambler', Oath.fang),
        ('runesmith', Oath.moth),
        ('warden', Oath.moth),
      ]) {
        var boss = 0, two = 0, won = 0, hash = 17;
        for (var seed = 65; seed <= 96; seed++) {
          final c = GameController(
            saveDirOverride: Directory.systemTemp.createTempSync().path,
          )..debugNextRunSeed = seed;
          c.startRun(character: who, boons: true, difficulty: 'normal');
          if (wild) c.selectOath(oath, wild: true);
          var b = false, p = false;
          for (var i = 0; i < 1000; i++) {
            final cmd = botCmd(c.sim!);
            if (cmd == null) break;
            c.apply(cmd);
            if (c.sim!.enemy?['boss'] == true) {
              b = true;
              if (c.sim!.enemy!['act'] != null) p = true;
            }
          }
          if (b) boss++;
          if (p) two++;
          if (c.phase == 'run_won') won++;
          hash = (hash * 31 + c.sim!.stateHash()) & 0x3fffffff;
        }
        // ignore: avoid_print
        print('BENCH wild=$wild $who boss=$boss/32 phase2=$two won=$won hash=$hash');
      }
    }
  });
}
