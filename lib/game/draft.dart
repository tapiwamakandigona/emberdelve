import 'dart:math';
import '../sim/sim.dart';
import '../sim/run_dice.dart';
import '../sim/relic_hooks.dart';

typedef Fit = ({double pair, double triple});

/// Probability the candidate itself matches at least one or two existing
/// dice on a fresh roll. Integrate over faces, never sample a future hand.
Fit draftFit(Sim sim, String offer) {
  Map<int, double> faces(String id) {
    final d = resolveRunDie(sim.run, id).def;
    final n = sim.hasMutator('all_d4') ? min(4, d.size) : d.size;
    final floor = max(
      relicSum(sim, 'min_roll'),
      d.mods['min_value'] as int? ?? 1,
    );
    final weights = <int, double>{};
    for (int i = 1; i <= n; i++) {
      final v = max(floor, i);
      weights[v] = (weights[v] ?? 0) + 1 / n;
    }
    return weights;
  }

  final pool = (sim.player['dice'] as List).cast<String>().map(faces).toList();
  double pair = 0, triple = 0;
  for (final face in faces(offer).entries) {
    double none = 1, one = 0;
    for (final die in pool) {
      final p = die[face.key] ?? 0;
      one = one * (1 - p) + none * p;
      none *= 1 - p;
    }
    pair += face.value * (1 - none);
    triple += face.value * (1 - none - one);
  }
  return (pair: pair.clamp(0, 1), triple: triple.clamp(0, 1));
}
