// ignore_for_file: avoid_print
// bin/curve.dart — where runs end, with and without the Rising Curve.
//
//   dart --packages=.dart_tool/package_config.json bin/curve.dart [seeds]
//
// Players: the greedy bot, one that never rerolls and guesses one die in
// three, one that picks attack or block at random, one that only attacks.
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/rng.dart';
import 'package:emberdelve/sim/sim.dart';

Map<String, Object?>? play(Sim sim, String who, Rng r, String diff, bool curve) {
  final cmd = botCmd(sim, difficulty: diff, curve: curve);
  if (who == 'bot' || sim.phase != 'player_turn' || cmd == null) return cmd;
  final rolled = sim.player['rolled'] as List?;
  if (rolled == null) return {'type': 'roll'};
  final assigned = sim.player['assigned'] as Map;
  for (var i = 1; i <= rolled.length; i++) {
    if (assigned['$i'] != null) continue;
    if (who == 'casual') {
      final t = cmd['type'];
      if (t == 'reroll' || t == 'reroll_risky') return _guess(sim, i, r);
      return r.range(1, 3) == 1 ? _guess(sim, i, r) : cmd;
    }
    if (who == 'attacker') return _legal(sim, i, 'attack');
    return _guess(sim, i, r);
  }
  return {'type': 'end_turn'};
}

Map<String, Object?> _guess(Sim sim, int die, Rng r) =>
    _legal(sim, die, r.range(1, 2) == 1 ? 'attack' : 'block');
Map<String, Object?> _legal(Sim sim, int die, String action) {
  final probe = Sim.restore(sim.snapshot());
  final other = action == 'attack' ? 'block' : 'attack';
  final bad = probe
      .apply({'type': 'assign', 'die': die, 'action': action})
      .any((e) => e['type'] == 'invalid_command');
  return {'type': 'assign', 'die': die, 'action': bad ? other : action};
}

void main(List<String> args) {
  final n = args.isEmpty ? 300 : int.parse(args[0]);
  print('player     diff    curve  wins  fight1  fight2  later  boss met/won');
  for (final who in ['bot', 'casual', 'random', 'attacker']) {
    for (final diff in ['easy', 'normal', 'hard']) {
      for (final curve in [false, true]) {
        var wins = 0, one = 0, two = 0, later = 0, met = 0, beat = 0;
        for (var seed = 1; seed <= n; seed++) {
          final sim = Sim(seed);
          final r = Rng.create(seed * 7919 + 13, 'player');
          var saw = false;
          for (var k = 0; k < 4000; k++) {
            final cmd = play(sim, who, r, diff, curve);
            if (cmd == null) break;
            sim.apply(cmd);
            if (sim.enemy?['boss'] == true) saw = true;
          }
          if (saw) met++;
          if (sim.phase == 'run_won') {
            wins++;
            beat++;
          } else {
            final w = sim.run!['fights_won'] as int;
            w == 0 ? one++ : w == 1 ? two++ : later++;
          }
        }
        String p(int v) => '${(100 * v / n).round()}%'.padLeft(5);
        print('${who.padRight(10)} ${diff.padRight(7)} ${curve ? 'on ' : 'off'}  '
            '${p(wins)}  ${p(one)}   ${p(two)}  ${p(later)}  $met/$beat');
      }
    }
  }
}
