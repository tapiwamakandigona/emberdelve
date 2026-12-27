// ignore_for_file: avoid_print
// bin/modes.dart — how the Rising Curve lands in modes bin/curve.dart skips:
// every delver, and the Short Delve.
//
//   dart --packages=.dart_tool/package_config.json bin/modes.dart [seeds] [short|cast] [delver ...]
//
// Off = the numbers before the curve, on = what the campaign ships today.
import 'package:emberdelve/data/characters.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/sim.dart';

import 'curve.dart' show play;
import 'package:emberdelve/sim/rng.dart';

typedef Tally = ({int wins, int early, int met, int beat});

Tally measure(int n, String who, String diff, bool curve,
    {String character = 'kindler', List<String> mutators = const [], int rung = 0}) {
  var wins = 0, early = 0, met = 0;
  for (var seed = 1; seed <= n; seed++) {
    final sim = Sim(seed);
    final r = Rng.create(seed * 7919 + 13, 'player');
    var saw = false;
    for (var k = 0; k < 4000; k++) {
      // Only the opening command carries the mode; every later one is the same.
      final cmd = sim.phase == 'idle'
          ? botCmd(sim,
              character: character,
              difficulty: diff,
              mutators: mutators,
              ascension: rung,
              curve: curve)
          : play(sim, who, r, diff, curve);
      if (cmd == null) break;
      sim.apply(cmd);
      if (sim.enemy?['boss'] == true) saw = true;
    }
    if (saw) met++;
    if (sim.phase == 'run_won') {
      wins++;
    } else if ((sim.run!['fights_won'] as int) < 2) {
      early++;
    }
  }
  return (wins: wins, early: early, met: met, beat: wins);
}

void main(List<String> args) {
  final n = args.isEmpty ? 300 : int.parse(args[0]);
  final mode = args.length > 1 ? args[1] : 'short';
  final names = args.length > 2 ? args.sublist(2) : ['kindler'];
  for (final name in names) {
    characterDef(name);
    for (final who in ['bot', 'casual']) {
      for (final diff in ['easy', 'normal', 'hard']) {
        final row = [
          for (final curve in [false, true])
            measure(n, who, diff, curve,
                character: name,
                mutators: mode == 'short' ? const ['short_road'] : const []),
        ];
        String p(int v, int of) =>
            of == 0 ? '  -' : '${(100 * v / of).round()}%'.padLeft(4);
        print('$mode ${name.padRight(13)} ${who.padRight(7)} ${diff.padRight(7)}'
            ' wins ${p(row[0].wins, n)} ->${p(row[1].wins, n)}'
            '  lost early ${p(row[0].early, n)} ->${p(row[1].early, n)}'
            '  boss ${p(row[0].beat, row[0].met)} ->${p(row[1].beat, row[1].met)}');
      }
    }
  }
}
