// bin/descent.dart — measures the Eternal Descent.
// Usage: dart run bin/descent.dart [seeds] [easy|normal|hard] [keep|nokeep]
// Plays each seed with two test players (greedy and tactician), twice: once
// starting below, and once after winning the campaign above. Prints win rate,
// where runs end and how long fights take. A test player is not a person:
// read these as regressions, not as difficulty.
import 'package:emberdelve/data/characters.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/sim.dart';
import 'package:emberdelve/sim/tactician.dart';

void main(List<String> args) {
  final seeds = args.isNotEmpty ? int.parse(args[0]) : 100;
  final difficulty = args.length > 1 ? args[1] : 'normal';
  final cast = ['kindler', 'warden', 'gambler', 'runesmith', 'sounder'];
  for (final direct in [true, false]) {
    for (final smart in [false, true]) {
      final wins = <String, int>{}, tries = <String, int>{};
      final deaths = <String, int>{}, kept = <int>[0];
      final turns = <String, List<int>>{};
      var depth = 0, spared = 0, invalid = 0, stuck = 0, reached = 0, heard = 0;
      for (var s = 1; s <= seeds; s++) {
        final who = cast[s % cast.length];
        characterDef(who);
        final brain = Tactician(
          character: who,
          difficulty: difficulty,
          mutators: direct ? const ['eternal'] : const [],
          keeps: !(args.length > 2 && args[2] == 'nokeep'),
        );
        final sim = Sim(s * 7919);
        var below = direct;
        for (var i = 0; i < 6000; i++) {
          if (sim.phase == 'run_won' && !below) {
            below = true;
            reached++;
            sim.apply({'type': 'descend'});
          }
          final cmd = smart
              ? brain.next(sim)
              : botCmd(
                  sim,
                  character: who,
                  difficulty: difficulty,
                  mutators: direct ? const ['eternal'] : const [],
                );
          if (cmd == null) break;
          final foe = sim.enemy?['id'] as String?;
          for (final e in sim.apply(cmd)) {
            if (e['type'] == 'invalid_command') invalid++;
            if (e['type'] == 'die_kept' && below) kept[0]++;
            if (e['type'] == 'foe_spared') spared++;
            if (e['type'] == 'encounter_won' && below && foe != null) {
              turns.putIfAbsent(foe, () => []).add(e['turns'] as int);
            }
          }
          if (i == 5999) stuck++;
        }
        if (!below) continue;
        tries[who] = (tries[who] ?? 0) + 1;
        if (sim.run?['heard'] == true) heard++;
        // How deep does the same player get if it keeps going down?
        final further = Sim.restore(sim.snapshot());
        while (further.phase == 'run_won' &&
            (further.run!['deep'] as int) < 4) {
          further.apply({'type': 'descend'});
          for (var i = 0; i < 3000; i++) {
            final cmd = smart ? brain.next(further) : botCmd(further);
            if (cmd == null) break;
            further.apply(cmd);
          }
        }
        depth += further.run!['deep'] as int;
        if (sim.phase == 'run_won') {
          wins[who] = (wins[who] ?? 0) + 1;
        } else {
          final by = sim.enemy?['id'] as String? ?? '?';
          final act = sim.enemy?['act_no'] as int? ?? 0;
          final key = act > 0 ? '$by.$act' : by;
          deaths[key] = (deaths[key] ?? 0) + 1;
        }
      }
      final w = wins.values.fold<int>(0, (a, b) => a + b);
      final t = tries.values.fold<int>(0, (a, b) => a + b);
      // ignore: avoid_print
      print('\n${direct ? 'DIRECT' : 'AFTER WIN'} ${smart ? 'tactician' : 'greedy'} '
          '$difficulty: $w/$t  reached=$reached kept=${kept[0]} spared=$spared '
          'heard=$heard avgFathom=${(depth / (t == 0 ? 1 : t)).toStringAsFixed(1)} invalid=$invalid stuck=$stuck');
      // ignore: avoid_print
      print('  by delver: ${{for (final c in cast) c: '${wins[c] ?? 0}/${tries[c] ?? 0}'}}');
      // ignore: avoid_print
      print('  ended by: $deaths');
      // ignore: avoid_print
      print('  turns: ${{for (final e in turns.entries) e.key: (e.value.reduce((a, b) => a + b) / e.value.length).toStringAsFixed(1)}}');
    }
  }
}
