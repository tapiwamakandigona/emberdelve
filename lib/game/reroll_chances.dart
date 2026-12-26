import 'dart:math';
import '../sim/combos.dart';
import '../sim/relic_hooks.dart';
import '../sim/run_dice.dart';
import '../sim/sim.dart';

/// Count natural faces, including duplicates introduced by floors and the
/// risky penalty. Never sample or consult the run's random streams.
typedef Chances = ({int outcomes, int pairs, int triples, int straights});
Chances? rerollChances(Sim sim, Set<int> picks) {
  final raw = sim.player['rolled'] as List?;
  if (raw == null || picks.isEmpty || picks.length > 2) return null;
  final hand = raw.cast<int>().toList();
  final ids = sim.player['dice'] as List;
  final indexes = picks.toList()..sort();
  final penalty = sim.player['free_reroll'] == true ? 0 : 1;
  final floor = relicSum(sim, 'min_roll');
  final faces = <List<int>>[];
  for (final index in indexes) {
    if (index < 1 ||
        index > hand.length ||
        (sim.player['assigned'] as Map)['$index'] != null) {
      return null;
    }
    final die = resolveRunDie(sim.run, ids[index - 1] as String).def;
    final sides = sim.hasMutator('all_d4') ? min(4, die.size) : die.size;
    final low = max(floor, die.mods['min_value'] as int? ?? 1);
    faces.add([for (int i = 1; i <= sides; i++) max(1, max(low, i) - penalty)]);
  }
  int outcomes = 0, pairs = 0, triples = 0, straights = 0;
  void count(int depth) {
    if (depth < faces.length) {
      for (final v in faces[depth]) {
        hand[indexes[depth] - 1] = v;
        count(depth + 1);
      }
      return;
    }
    final result = detectCombos(hand);
    outcomes++;
    if (result.pairs.isNotEmpty) pairs++;
    if (result.hasTriple) triples++;
    if (result.hasStraight) straights++;
  }

  count(0);
  return (
    outcomes: outcomes,
    pairs: pairs,
    triples: triples,
    straights: straights,
  );
}
