// sim/tactician.dart — a stronger test player than the greedy bot.
// Pure Dart. Used by balance tools and tests only; the game never calls it.
//
// Every turn it builds a handful of plans (block just enough, all in, keep the
// best or the ringing dice), plays each on a copy of the sim and takes the one
// whose outcome scores best. It reads only what a player can see: the hand,
// the shown intent and the foe's trait. It never peeks at a future roll.

import 'autoplay.dart';
import 'combat.dart';
import 'sim.dart';

typedef Move = Map<String, Object?>;

double _score(Sim before, Sim after) {
  if (after.phase == 'run_lost' || (after.player['hp'] as int) <= 0) {
    return -1e6;
  }
  final hp0 = before.player['hp'] as int, hp1 = after.player['hp'] as int;
  if (after.enemy == null || after.phase != 'player_turn') {
    return 10000.0 + hp1 * 8;
  }
  final foe0 = before.enemy!['hp'] as int, foe1 = after.enemy!['hp'] as int;
  var echo = 0.0;
  for (final k in ((after.player['kept'] as Map?) ?? const {}).values) {
    echo += (k['echo'] as int) * .8 + (k['face'] as int) * .25;
  }
  final low = hp1 * 3 < (after.player['max_hp'] as int) ? 5.0 : 3.4;
  return (foe0 - foe1) * 1.0 -
      (hp0 - hp1) * low +
      echo -
      (after.enemy!['block'] as int) * .7 +
      ((after.enemy!['burn'] as int? ?? 0) * 1.5) +
      ((after.enemy!['even'] as int? ?? 0) * 26);
}

/// The commands for the rest of this turn, ending with `end_turn`.
List<Move> planTurn(Sim sim, {bool keeps = true}) {
  final n = (sim.player['dice'] as List).length;
  final cap = keeps ? keepCap(sim) : 0;
  List<Move>? best;
  var top = double.negativeInfinity;
  for (var keep = 0; keep <= cap; keep++) {
    for (final small in const [true, false]) {
      for (final margin in const [0, 4, 9, 999]) {
        for (final (lead, most) in const [(true, 1), (true, 3), (true, 99), (false, 99)]) {
          final trial = Sim.restore(sim.snapshot());
          final moves = <Move>[];
          var swings = 0;
          bool play(Move m) {
            if (trial.phase != 'player_turn') return false;
            final ok = !trial
                .apply(m)
                .any((e) => e['type'] == 'invalid_command');
            if (ok) moves.add(m);
            return ok;
          }

          List<int> open() => [
            for (var i = 1; i <= n; i++)
              if ((trial.player['assigned'] as Map)['$i'] == null) i,
          ];
          int face(int i) =>
              (trial.player['rolled'] as List)[i - 1] as int;
          final order = open()
            ..sort((a, b) => small ? face(a) - face(b) : face(b) - face(a));
          if (keep > 0) {
            final held = open()..sort((a, b) => face(b) - face(a));
            for (final d in held.take(keep)) {
              play({'type': 'keep', 'die': d});
            }
          }
          if (lead) {
            // Strike first with one die: pays the tax, sets the mirror.
            for (final d in order) {
              if (play({'type': 'assign', 'die': d, 'action': 'attack'})) {
                swings++;
                break;
              }
            }
          }
          for (final d in order) {
            if (!open().contains(d) || trial.phase != 'player_turn') continue;
            final intent = trial.enemy!['intent'] as Map;
            final hits = const {
              'attack',
              'attack_block',
              'charge',
            }.contains(intent['kind']);
            final need = hits
                ? (intent['amount'] as int) - (trial.player['block'] as int)
                : 0;
            if (need > margin || swings >= most) {
              if (play({'type': 'assign', 'die': d, 'action': 'block'})) {
                continue;
              }
            }
            if (play({'type': 'assign', 'die': d, 'action': 'attack'})) {
              swings++;
            } else {
              play({'type': 'assign', 'die': d, 'action': 'block'});
            }
          }
          if (trial.phase == 'player_turn') play({'type': 'end_turn'});
          final s = _score(sim, trial);
          if (s > top) {
            top = s;
            best = moves;
          }
        }
      }
    }
  }
  return best ?? const [];
}

/// Next command for a whole run: tactics in fights, the greedy bot elsewhere.
class Tactician {
  final List<Move> _queue = [];
  final String? character;
  final List<String> mutators;
  final String difficulty;

  /// False measures what the Keep rule is worth.
  final bool keeps;
  Tactician({
    this.character,
    this.mutators = const [],
    this.difficulty = 'normal',
    this.keeps = true,
  });

  Move? next(Sim sim) {
    if (sim.phase == 'player_turn' && sim.player['rolled'] != null) {
      if (_queue.isEmpty) {
        final greedy = botCmd(sim);
        if (greedy != null && greedy['type'] == 'reroll_risky') return greedy;
        _queue.addAll(planTurn(sim, keeps: keeps));
      }
      if (_queue.isNotEmpty) return _queue.removeAt(0);
    }
    _queue.clear();
    return botCmd(
      sim,
      character: character,
      mutators: mutators,
      difficulty: difficulty,
    );
  }
}
