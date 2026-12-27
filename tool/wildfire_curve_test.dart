// How the Rising Curve lands on Wildfire and plain Awakening runs, greedy bot.
// Run: flutter test tool/wildfire_curve_test.dart
//   SEEDS=200 DIFF=normal   (one line per delver, oath and rule set)
import 'dart:io';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/hunt.dart';
import 'package:emberdelve/meta/meta.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('sample', () {
    final env = Platform.environment;
    final n = int.parse(env['SEEDS'] ?? '200'), diff = env['DIFF'] ?? 'normal';
    MetaStore.dirOverride = Directory.systemTemp.createTempSync().path;
    final save = Directory.systemTemp.createTempSync().path;
    for (final (who, oath) in [
      ('kindler', Oath.fang),
      ('gambler', Oath.fang),
      ('runesmith', Oath.moth),
      ('warden', Oath.shield),
    ]) {
      for (final rules in ['plain', 'oath', 'wild']) {
        final out = <String>[];
        for (final curve in [false, true]) {
          var boss = 0, won = 0, early = 0;
          for (var seed = 1; seed <= n; seed++) {
            final c = GameController(saveDirOverride: save)
              ..debugNextRunSeed = seed;
            // The Forge gate would clamp Hard back to Normal.
            c.meta.forgeUnlocked = true;
            c.startRun(character: who, boons: true, difficulty: diff, curve: curve);
            expect(c.sim!.run!['difficulty'], diff);
            if (rules != 'plain') c.selectOath(oath, wild: rules == 'wild');
            var met = false;
            for (var i = 0; i < 4000; i++) {
              final cmd = botCmd(c.sim!);
              if (cmd == null) break;
              c.apply(cmd);
              if (c.sim!.enemy?['boss'] == true) met = true;
            }
            if (met) boss++;
            if (c.phase == 'run_won') {
              won++;
            } else if ((c.sim!.run!['fights_won'] as int) < 2) {
              early++;
            }
          }
          String p(int v, int of) => of == 0 ? '-' : '${(100 * v / of).round()}%';
          out.add('wins ${p(won, n)} early ${p(early, n)} boss ${p(won, boss)}');
        }
        // ignore: avoid_print
        print('MODES $diff $who $rules | off ${out[0]} | on ${out[1]}');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 9)));
}
