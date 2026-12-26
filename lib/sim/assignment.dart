// sim/assignment.dart — one pure source of truth for assignment arithmetic.
//
// Both combat resolution and the UI's exact-value preview call this function.
// It must stay side-effect free: callers perform mutations and emit events
// only after an allowed result is returned.

import '../data/deep.dart';
import '../data/relics.dart';
import 'keystones.dart';
import 'run_dice.dart';

class AssignmentResolution {
  final bool allowed;
  final int value;
  final String? invalidReason;
  final String? rune;
  final int runeBonus;

  /// Depth of the triggered rune's mark (1 or 2). Meaningful only when
  /// [rune] is non-null; combat reads it for the mend/gilt/echo payoffs
  /// that resolve outside the value math.
  final int runeTier;

  /// Pending Echo charge consumed by this assignment: the die that armed it
  /// and the amount it pays. Zero/null when no charge applies.
  final int? echoFromDie;
  final int echoBonus;

  /// Keystone hits, each `{keystone, amount}`, in catalog order. Combat emits
  /// one flat event per entry; the preview only needs their sum, already in
  /// [value].
  final List<Map<String, Object?>> keystoneHits;

  const AssignmentResolution._({
    required this.allowed,
    required this.value,
    this.invalidReason,
    this.rune,
    this.runeBonus = 0,
    this.runeTier = 1,
    this.echoFromDie,
    this.echoBonus = 0,
    this.keystoneHits = const [],
  });

  const AssignmentResolution.allowed(
    int value, {
    String? rune,
    int runeBonus = 0,
    int runeTier = 1,
    int? echoFromDie,
    int echoBonus = 0,
    List<Map<String, Object?>> keystoneHits = const [],
  }) : this._(
         allowed: true,
         value: value,
         rune: rune,
         runeBonus: runeBonus,
         runeTier: runeTier,
         echoFromDie: echoFromDie,
         echoBonus: echoBonus,
         keystoneHits: keystoneHits,
       );

  const AssignmentResolution.invalid(String reason)
    : this._(allowed: false, value: -1, invalidReason: reason);
}

int _ownedRelicSum(Map? run, String hook) {
  final owned = (run?['relics'] as List?)?.cast<String>() ?? const <String>[];
  if (owned.isEmpty) return 0;
  var total = 0;
  // Catalog order is stable. Addition is commutative, but retaining the same
  // iteration rule as relic_hooks.dart keeps all aggregation deterministic.
  for (final id in relicsOrder) {
    if (owned.contains(id)) total += relics[id]!.hooks[hook] ?? 0;
  }
  for (final id in deepRelicsOrder) {
    if (owned.contains(id)) total += deepRelics[id]!.hooks[hook] ?? 0;
  }
  return total;
}

/// Resolve exactly what assigning one rolled die would contribute.
///
/// [die] is one-based, matching the public command protocol. The caller
/// validates turn phase and roll/index presence before calling; this function
/// owns action compatibility and every additive assignment modifier.
AssignmentResolution resolveAssignment({
  required Map player,
  required Map enemy,
  required Map? run,
  required int die,
  required String action,
}) {
  if (action != 'attack' && action != 'block') {
    return const AssignmentResolution.invalid('unknown_action');
  }

  final resolvedDie = resolveRunDie(
    run,
    (player['dice'] as List).cast<String>()[die - 1],
  );
  final def = resolvedDie.def;
  final mods = def.mods;
  if (action == 'attack' && mods['block_only'] == true) {
    return const AssignmentResolution.invalid('die_is_block_only');
  }
  if (action == 'block' && mods['attack_only'] == true) {
    return const AssignmentResolution.invalid('die_is_attack_only');
  }

  final rolled = (player['rolled'] as List).cast<int>();
  final maxed = (player['rolled_max'] as List?)?.cast<bool>();
  final onMax = (maxed != null && maxed[die - 1])
      ? (mods['on_max_bonus'] as int? ?? 0)
      : 0;
  final combo = (player['combo_bonus'] as List?)?.cast<int>();

  var face = rolled[die - 1];
  if (mods['mirror'] == true) {
    final last = player['last_face'] as int? ?? 0;
    if (last > face) face = last;
  }
  var value = face + onMax + (combo != null ? combo[die - 1] : 0);
  final twin = mods['twin'] as int? ?? 0;
  if (twin > 0) {
    for (var i = 0; i < rolled.length; i++) {
      if (i != die - 1 && rolled[i] == rolled[die - 1]) {
        value += twin;
        break;
      }
    }
  }
  value += (player['echo'] as Map?)?['$die'] as int? ?? 0;
  if (action == 'attack') {
    value +=
        (mods['attack_bonus'] as int? ?? 0) +
        _ownedRelicSum(run, 'attack_flat');
    if (enemy['boss'] == true || enemy['elite'] == true) {
      value += _ownedRelicSum(run, 'elite_damage');
    }
  } else {
    value +=
        (mods['block_bonus'] as int? ?? 0) + _ownedRelicSum(run, 'block_flat');
  }
  final naturalFaces = (player['rolled_face'] as List?)?.cast<int>();
  final runeFaceMatches =
      resolvedDie.custom &&
      naturalFaces != null &&
      naturalFaces[die - 1] == resolvedDie.temperedFace;
  var runeBonus = 0;
  String? triggeredRune;
  // v0.155.0 The Deep Mark: a deepened mark (tier 2) pays one step more —
  // blade/aegis +3 here; echo/mend/gilt/surge scale at their own payoff
  // sites, which read [runeTier] off the resolution or the die.
  final runeTier = resolvedDie.tier;
  if (runeFaceMatches) {
    final rune = resolvedDie.rune;
    if (rune == 'blade' && action == 'attack') {
      triggeredRune = rune;
      runeBonus = runeTier >= 2 ? 3 : 2;
    } else if (rune == 'aegis' && action == 'block') {
      triggeredRune = rune;
      runeBonus = runeTier >= 2 ? 3 : 2;
    } else if (rune == 'echo') {
      // Echo pays by arming the opposite verb, not by raising this value.
      triggeredRune = rune;
    } else if (rune == 'mend') {
      // v0.124.0 Mend pays in HP after the assignment resolves (combat
      // layer), not by raising this value — echo precedent.
      triggeredRune = rune;
    } else if (rune == 'gilt') {
      // v0.130.0 Gilt pays 2 gold after the assignment resolves — the
      // on_max_gold precedent makes mid-combat gold legal (incidental
      // economy, not a phase/reward).
      triggeredRune = rune;
    }
  }
  value += runeBonus;

  // Keystones sit between the rune bonus and the Echo charge. Each hit is
  // reported so combat can emit one flat `keystone_triggered` per keystone
  // while the preview shows the identical total.
  final hits = <Map<String, Object?>>[];
  final assigned = (player['assigned'] as Map?) ?? const {};

  if (hasKeystone(run, 'ashen_edge') &&
      action == 'attack' &&
      player['ashen_used'] != true) {
    // "Every OTHER die still unspent": the die being assigned never counts
    // itself, so a lone final die pays nothing.
    var unspent = 0;
    for (var i = 1; i <= rolled.length; i++) {
      if (i != die && assigned['$i'] == null) unspent++;
    }
    if (unspent > 0) {
      value += unspent;
      hits.add({'keystone': 'ashen_edge', 'amount': unspent});
    }
  }

  if (hasKeystone(run, 'crown_of_twelve')) {
    final pool = (player['dice'] as List).cast<String>();
    final sizes = <int>{};
    for (var i = 1; i <= pool.length; i++) {
      if (assigned['$i'] != null && assigned['$i'] != 'keep') {
        sizes.add(resolveRunDie(run, pool[i - 1]).def.size);
      }
    }
    sizes.add(def.size);
    final bonus = sizes.length - 1;
    if (bonus > 0) {
      value += bonus;
      hits.add({'keystone': 'crown_of_twelve', 'amount': bonus});
    }
  }

  if (hasKeystone(run, 'twin_bellows')) {
    final last = player['bellows_action'] as String?;
    if (last != null && last != action) {
      final streak = (player['bellows_streak'] as int? ?? 0) + 1;
      final bonus = streak > 3 ? 3 : streak;
      value += bonus;
      hits.add({'keystone': 'twin_bellows', 'amount': bonus});
    }
  }

  // A pending Echo charge is the last additive term (contract §Arithmetic
  // order). It is armed by a previous assignment, so it can never pay the
  // assignment that armed it.
  final pending = player['echo_pending'];
  var echoBonus = 0;
  int? echoFromDie;
  if (pending is Map && pending['action'] == action) {
    echoBonus = pending['amount'] as int? ?? 0;
    echoFromDie = pending['die'] as int?;
    value += echoBonus;
  }

  // The Deep: what this foe does to the die, last of all, so the preview and
  // the blow can never disagree.
  value = _throughTrait(enemy, assigned, action, value);

  return AssignmentResolution.allowed(
    value,
    rune: triggeredRune,
    runeBonus: runeBonus,
    runeTier: triggeredRune == null ? 1 : runeTier,
    echoFromDie: echoFromDie,
    echoBonus: echoBonus,
    keystoneHits: hits,
  );
}

int _throughTrait(Map enemy, Map assigned, String action, int value) {
  final trait = enemy['trait'];
  if (trait == null) return value;
  final n = enemy['trait_n'] as int? ?? 0;
  if (trait == FoeTrait.tax.name) {
    if (assigned.values.any((v) => v != 'keep')) return value;
    return value - n < 1 ? 1 : value - n;
  }
  if (action != 'attack') return value;
  if (trait == FoeTrait.shell.name && value < n) {
    return value ~/ 2 < 1 ? 1 : value ~/ 2;
  }
  if (trait == FoeTrait.swarm.name && value > n) return n;
  return value;
}
