// sim/run_layer.dart — Run layer (v3): map position, node entry, rewards,
// rest+forge, shop, events, gold, relics, and the run win/loss ledger with
// the fair-death insight payout.
// SEALED SIM MODULE: pure Dart, no Flutter imports, no dart:io, no Random.
//
// Seam rules (docs/m3-contract.md §1 — LAW): combat.dart sets sim.combatOver;
// after EVERY dispatched command sim.dart calls runPost, which performs all
// run-level transitions. New sub-systems (shop, event, forge) live here.
//
// RNG discipline:
//   map     -> map generation only
//   combat  -> dice rolls + enemy spawn pick
//   loot    -> ember/gold amounts, reward + shop + insight picks, and the
//              random die/relic GRANTS inside events
//   shuffle -> event deck order + random die LOSS inside events
//   offer   -> map reward telegraphs (per-node offers precomputed at start_run)
//   boon    -> starting-boon 1-of-3 offering (start_run {boons:true})

import '../data/boons.dart';
import '../data/characters.dart';
import '../data/deep.dart';
import '../data/dice.dart';
import '../data/enemies.dart';
import '../data/events.dart';
import '../data/insights.dart';
import '../data/relics.dart';
import 'combat.dart';
import 'keystones.dart';
import 'map_gen.dart';
import 'relic_hooks.dart';
import 'run_dice.dart';
import 'sim.dart';

void _push(List<Map<String, Object?>> events, Map<String, Object?> ev) =>
    events.add(ev);

void _invalid(List<Map<String, Object?>> events, String reason) =>
    _push(events, {'type': 'invalid_command', 'reason': reason});

// Enemy pools built deterministically from enemiesOrder, filtered by fromLayer
// at spawn time.
List<String> _regularsFor(int layer) => [
  for (final id in enemiesOrder)
    if (!enemies[id]!.boss &&
        !enemies[id]!.elite &&
        enemies[id]!.fromLayer <= layer)
      id,
];
List<String> _elitesFor(int layer) => [
  for (final id in enemiesOrder)
    if (enemies[id]!.elite && enemies[id]!.fromLayer <= layer) id,
];
// v0.4 boss variety: the run's boss is a PURE function of the run seed — no
// RNG stream is consumed, so every other seeded stream (map, combat, loot,
// boon, offer, shop) is byte-identical to the single-boss sim. Runs whose
// seed maps to the Ember Tyrant replay identically to pre-variety builds,
// which keeps the v6 golden anchor valid. Daily runs share a seed, so every
// player faces the same boss that day.
final List<String> _bossIds = [
  for (final id in enemiesOrder)
    if (enemies[id]!.boss) id,
];

/// The boss this run is walking toward. Below the kiln the fathom decides.
String bossForRun(Sim sim) {
  final fathom = sim.run?['deep'] as int? ?? 0;
  return fathom > 0 ? deepBoss(fathom) : bossForSeed(sim.runSeed);
}

bool _isDeep(Sim sim) => sim.run?['deep'] != null;

List<String> _deepFoes(int layer, {required bool elite}) => [
  for (final id in deepEnemiesOrder)
    if (!deepEnemies[id]!.boss &&
        deepEnemies[id]!.elite == elite &&
        deepEnemies[id]!.fromLayer <= layer)
      id,
];

String bossForSeed(int seed) => _bossIds[seed % _bossIds.length];

int _rollEmbers(Sim sim) => sim.rng['loot']!.range(8, 20);
int _rollGold(Sim sim) => sim.rng['loot']!.range(12, 22);

// Tier ceiling for reward/shop dice by map layer (keeps the early curve gentle).
int _tierCeiling(int layer) => layer <= 3 ? 1 : (layer <= 6 ? 2 : 3);

// v0.49.0 The Shorter Road: on the six-layer format the reward arc is
// compressed to match the climb — dice offers and shop stock read the tier
// ceiling three floors deep, so a short delve still walks the full
// tier-1 -> tier-3 arc before its boss. Absent the mutator this is exactly
// [_tierCeiling] (goldens and pinned seeds untouched by construction).
int _offerCeiling(Sim sim, int layer) =>
    _tierCeiling(sim.hasMutator('short_road') ? layer + 3 : layer);

// Heal the player by `amount`, capped at max hp. Returns the actual heal.
int _heal(Sim sim, int amount) {
  final p = sim.player;
  final hp = p['hp'] as int, maxHp = p['max_hp'] as int;
  var h = amount;
  if (hp + h > maxHp) h = maxHp - hp;
  if (h < 0) h = 0;
  p['hp'] = hp + h;
  return h;
}

// Add a relic to the run; apply its one-time max_hp hook on pickup.
void _grantRelic(Sim sim, String id, List<Map<String, Object?>> events) {
  final relics0 = sim.run!['relics'] as List;
  if (relics0.contains(id)) return;
  relics0.add(id);
  final mh = relicDef(id).hooks['max_hp'] ?? 0;
  if (mh > 0) {
    sim.player['max_hp'] = (sim.player['max_hp'] as int) + mh;
    sim.player['hp'] = (sim.player['hp'] as int) + mh;
  }
  _push(events, {'type': 'relic_gained', 'relic': id});
}

void _gainGold(
  Sim sim,
  int amount,
  List<Map<String, Object?>> events, [
  String? source,
]) {
  sim.run!['gold'] = (sim.run!['gold'] as int) + amount;
  _push(events, {
    'type': 'gold_gained',
    'amount': amount,
    'total': sim.run!['gold'],
    if (source != null) 'source': source,
  });
}

// ---------------------------------------------------------------------------
// command handlers
// ---------------------------------------------------------------------------

void runStartRun(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'idle') return _invalid(events, 'not_idle');
  final ascension = (cmd['ascension'] is int) ? cmd['ascension'] as int : 0;
  // Difficulty (v0.3.2): easy / normal / hard. Unknown or missing values fall
  // back to 'normal', so old saves and old command scripts replay unchanged
  // (no simVersion bump; the golden anchor proves normal ≡ pre-difficulty).
  const difficulties = {'easy', 'normal', 'hard'};
  final difficulty = difficulties.contains(cmd['difficulty'])
      ? cmd['difficulty'] as String
      : 'normal';
  // P3 Weekly Delve modifiers. Set once, here, from the start command; empty
  // for every normal/Daily run so all mutator branches below are skipped and
  // the golden anchor is untouched. Unknown ids are simply ignored by the
  // seams that consume them, so a future catalog entry can't crash old code.
  sim.mutators = (cmd['mutators'] is List)
      ? (cmd['mutators'] as List).whereType<String>().toSet()
      : <String>{};
  final charId = cmd['character'] as String?;
  final ch = characterDef(charId);
  // Apply character loadout.
  sim.player['max_hp'] = ch.maxHp;
  sim.player['hp'] = ch.maxHp;
  sim.player['dice'] = List<String>.from(ch.startDice);
  sim.run = <String, dynamic>{
    'embers': 0,
    'fights_won': 0,
    'gold': 0,
    'relics': <String>[],
    'insight': null,
    'seen_events': <String>[],
    'pending_splash': 0,
    'ascension': ascension,
    'character': ch.id,
    'difficulty': difficulty,
    'custom_dice': <String, dynamic>{},
    'next_custom_die': 1,
    'tempers_used': 0,
    'keystones': <String>[],
  };
  sim.turnsTotal = 0;
  // v0.135.0 The Runesmith: marks worked before the first floor — pure
  // data application, no RNG, no counters (the smith's work, not the
  // player's: tempers_used and runes_tempered stay untouched, so the
  // temper cap and the Six Marks bank are the player's alone).
  for (final t in ch.startTempers) {
    final idx = t['die'] as int;
    final pool = sim.player['dice'] as List;
    if (idx < 1 || idx > pool.length) continue;
    final next = sim.run!['next_custom_die'] as int;
    final customId = 'custom_$next';
    // v0.158.0 The Shieldwright: a smith's mark may arrive DEEP. Same
    // optional-key contract as the save shape (v0.155.0): absent = tier 1,
    // so every earlier delver's record stays byte-identical.
    (sim.run!['custom_dice'] as Map)[customId] = {
      'base': pool[idx - 1],
      'face': t['face'],
      'rune': t['rune'],
      if ((t['tier'] as int? ?? 1) >= 2) 'tier': 2,
    };
    pool[idx - 1] = customId;
    sim.run!['next_custom_die'] = next + 1;
  }
  if (ch.startRelic != null) {
    _grantRelic(sim, ch.startRelic!, events);
  }
  if (ch.keep > 0) sim.run!['keep'] = ch.keep;
  // A direct descent skips the kiln: the delver arrives with a loadout worth
  // about one short campaign, then the same city everyone else walks into.
  final eternal = sim.hasMutator('eternal');
  if (eternal) {
    (sim.player['dice'] as List).addAll(eternalKit);
    _enterDeep(sim, 1);
    _gainGold(sim, 40, events, 'descent');
  }
  // v0.49.0 The Shorter Road: the short_road mutator swaps in the 6-layer
  // MapCfg at generation time. Same rng stream, same generator — absent the
  // mutator this call is byte-identical to every release before it.
  final map = generateMap(
    sim.rng['map']!,
    eternal
        ? deepCfg
        : sim.hasMutator('short_road')
        ? shortRoadCfg
        : const MapCfg(),
  );
  map['position'] = map['start'];
  map['visited'] = <int>[map['start'] as int];
  // P3 mutators reshape the map BEFORE reward telegraphs resolve, so the
  // "elites drop a guaranteed rare" preview stays honest for converted
  // nodes. These transforms consume NO rng (pure relabels of the already-
  // generated map), and the whole block is skipped when mutators is empty —
  // normal runs generate and telegraph exactly as before.
  if (sim.mutators.isNotEmpty) _applyMapMutators(sim, map);
  _resolveRewardTelegraphs(sim, map);
  sim.map = map;
  final nodeCount = (map['nodes'] as Map).length;
  _push(events, {
    'type': 'run_started',
    'seed': sim.runSeed,
    'nodes': nodeCount,
    'layers': map['layers'],
    'character': ch.id,
    'ascension': ascension,
    // Only stamped when off-normal so pre-difficulty event logs (and the
    // golden hash) stay byte-identical for normal runs.
    if (difficulty != 'normal') 'difficulty': difficulty,
    // Likewise only stamped on the Weekly Delve (sorted, comma-joined) so
    // normal/Daily event logs and every golden are unchanged.
    if (sim.mutators.isNotEmpty)
      'mutators': (sim.mutators.toList()..sort()).join(','),
  });
  if (cmd['boons'] == true) {
    // Restart flow (m4 §6): deterministic 1-of-3 starting-boon offering from
    // the seeded `boon` stream (without replacement over boonsOrder).
    final pool = List<String>.from(boonsOrder);
    final picks = <String>[];
    for (var k = 0; k < 3 && pool.isNotEmpty; k++) {
      picks.add(pool.removeAt(sim.rng['boon']!.range(1, pool.length) - 1));
    }
    sim.boons = picks;
    sim.phase = 'boon';
    _push(events, {
      'type': 'boon_offered',
      'b1': picks[0],
      'b2': picks.length > 1 ? picks[1] : null,
      if (picks.length > 2) 'b3': picks[2],
    });
  } else {
    sim.phase = 'map';
  }
}

void _enterDeep(Sim sim, int fathom) {
  final run = sim.run!;
  run['deep'] = fathom;
  if (fathom == 1) run['keep'] = (run['keep'] as int? ?? 0) + deepKeep;
  run['seen_events'] = <String>[];
  run.remove('heard');
}

/// cmd: { type:"descend" } — legal only from a won run. The city below is a
/// new map on the same dice, relics and gold. The victory above has already
/// been paid out by the caller, so the ember ledger starts again at zero and
/// nothing earned so far can be lost.
void runDescend(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'run_won' || sim.run == null) {
    return _invalid(events, 'nothing_below');
  }
  final run = sim.run!;
  final fathom = (run['deep'] as int? ?? 0) + 1;
  _enterDeep(sim, fathom);
  run['embers'] = 0;
  run['fights_won'] = 0;
  run['pending_splash'] = 0;
  final max = sim.player['max_hp'] as int;
  final healed = _heal(sim, fathom == 1 ? max : max * 6 ~/ 10);
  final map = generateMap(sim.rng['map']!, deepCfg);
  map['position'] = map['start'];
  map['visited'] = <int>[map['start'] as int];
  _resolveRewardTelegraphs(sim, map);
  sim.map = map;
  sim.enemy = null;
  sim.phase = 'map';
  _push(events, {
    'type': 'descended',
    'fathom': fathom,
    'healed': healed,
    'hp': sim.player['hp'],
  });
}

/// cmd: { type:"choose_boon", index:<0 skip | 1-based pick> }
void runChooseBoon(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'boon' || sim.boons == null) {
    return _invalid(events, 'not_boon_phase');
  }
  final i = cmd['index'];
  final picks = sim.boons!;
  if (i is! int || i < 0 || i > picks.length) {
    return _invalid(events, 'no_such_boon');
  }
  if (i == 0) {
    _push(events, {'type': 'boon_skipped'});
  } else {
    final def = boonDef(picks[i - 1]);
    final gold = (def.effects['gold'] as int?) ?? 0;
    if (gold > 0) _gainGold(sim, gold, events, 'boon');
    final maxHp = (def.effects['max_hp'] as int?) ?? 0;
    if (maxHp > 0) {
      sim.player['max_hp'] = (sim.player['max_hp'] as int) + maxHp;
      sim.player['hp'] = (sim.player['hp'] as int) + maxHp;
      _push(events, {
        'type': 'max_hp_changed',
        'amount': maxHp,
        'max_hp': sim.player['max_hp'],
      });
    }
    final gainDie = def.effects['gain_die'] as String?;
    if (gainDie != null) {
      (sim.player['dice'] as List).add(gainDie);
      _push(events, {'type': 'die_gained', 'die': gainDie});
    }
    final embers = (def.effects['embers'] as int?) ?? 0;
    if (embers > 0) {
      sim.run!['embers'] = (sim.run!['embers'] as int) + embers;
      _push(events, {
        'type': 'embers_gained',
        'amount': embers,
        'total': sim.run!['embers'],
      });
    }
    _push(events, {'type': 'boon_chosen', 'boon': def.id});
  }
  sim.boons = null;
  sim.phase = 'map';
}

// Reward telegraphs (m4 §5): pre-resolve every combat node's die offers from
// the seeded `offer` stream at start_run (node-id order), and stamp an honest
// `reward_preview` on the node — the exact best die the fight will offer.
// Elites always carry one guaranteed tier-3 (rare) die. runPost serves these
// stored offers verbatim, so the preview can never lie.
// P3 Weekly Delve map transforms. Pure relabels of an already-generated map;
// consumes NO rng, so the map layout and every downstream rng draw are the
// same as an unmutated run of the same seed — only node KINDS change. Only
// middle nodes are ever touched; start and boss are left alone.
//
//   elites_only  every regular fight -> elite (each combat can drop a rare).
//   no_shops     every shop -> fight (removes the map's only gold sink).
//   no_rests     every rest -> fight (Cold Camps: heal by shop/event/relic).
//
// Unknown mutator ids are ignored here (forward-compatible with the catalog).
void _applyMapMutators(Sim sim, Map<String, Object?> map) {
  final nodes = (map['nodes'] as Map).cast<String, Map>();
  final count = nodes.length;
  final elitesOnly = sim.hasMutator('elites_only');
  final noShops = sim.hasMutator('no_shops');
  final noRests = sim.hasMutator('no_rests');
  // Walk in numeric id order for determinism; skip start (1) and boss (last).
  // Two independent passes in one loop so the mutators compose: a shop first
  // becomes a fight (no_shops), and that fight can then become an elite
  // (elites_only). The Weekly Delve runs one mutator at a time, but keeping
  // them orthogonal means a future "double week" needs no new code.
  for (var id = 2; id <= count - 1; id++) {
    final node = nodes['$id']!;
    if (noRests && node['kind'] == 'rest') node['kind'] = 'fight';
    if (noShops && node['kind'] == 'shop') node['kind'] = 'fight';
    if (elitesOnly && node['kind'] == 'fight') node['kind'] = 'elite';
  }
}

void _resolveRewardTelegraphs(Sim sim, Map<String, Object?> map) {
  final offer = sim.rng['offer']!;
  final nodes = (map['nodes'] as Map).cast<String, Map>();
  final count = nodes.length;
  for (var id = 1; id <= count; id++) {
    final node = nodes['$id']!;
    final kind = node['kind'];
    if (kind != 'fight' && kind != 'elite') continue;
    final layer = node['layer'] as int;
    final ceiling = _offerCeiling(sim, layer);
    if (_isDeep(sim)) {
      // Below: one die of the city first, then anything worth carrying.
      final shelf = [
        ...deepDiceOrder,
        for (final d in diceOrder)
          if (dice[d]!.tier >= 2) d,
      ];
      final lead = [
        for (final d in deepDiceOrder)
          if (kind != 'elite' || deepDice[d]!.tier == 3) d,
      ];
      final picks = [lead[offer.range(1, lead.length) - 1]];
      shelf.remove(picks.first);
      while (picks.length < 3) {
        picks.add(shelf.removeAt(offer.range(1, shelf.length) - 1));
      }
      node['offers'] = picks;
      node['reward_preview'] = picks.first;
      continue;
    }
    final pool = [
      for (final d in diceOrder)
        if (dice[d]!.tier <= ceiling) d,
    ];
    final offers = <String>[];
    if (kind == 'elite') {
      final rares = [
        for (final d in diceOrder)
          if (dice[d]!.tier == 3) d,
      ];
      offers.add(rares[offer.range(1, rares.length) - 1]);
    }
    final n = offer.range(2, 3);
    final rest = [
      for (final d in pool)
        if (!offers.contains(d)) d,
    ];
    while (offers.length < n && rest.isNotEmpty) {
      offers.add(rest.removeAt(offer.range(1, rest.length) - 1));
    }
    node['offers'] = offers;
    // Preview = the single best die on offer (highest tier, then size).
    var best = offers[0];
    for (final d in offers) {
      final a = dice[d]!, b = dice[best]!;
      if (a.tier > b.tier || (a.tier == b.tier && a.size > b.size)) best = d;
    }
    node['reward_preview'] = best;
  }
}

void runChooseNode(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'map') return _invalid(events, 'not_map_phase');
  final target = cmd['node'];
  final map = sim.map!;
  final position = map['position'] as int;
  final out = ((map['edges'] as Map)['$position'] as List).cast<int>();
  if (target is! int || !out.contains(target)) {
    return _invalid(events, 'not_adjacent');
  }
  map['position'] = target;
  (map['visited'] as List).add(target);
  final node = (map['nodes'] as Map)['$target'] as Map;
  final layer = node['layer'] as int;
  _push(events, {
    'type': 'node_entered',
    'node': target,
    'kind': node['kind'],
    'layer': layer,
  });
  switch (node['kind']) {
    case 'fight':
      final pool = _isDeep(sim)
          ? _deepFoes(layer, elite: false)
          : _regularsFor(layer);
      combatBegin(
        sim,
        pool[sim.rng['combat']!.range(1, pool.length) - 1],
        false,
        events,
        // Nothing below is a first fight: no early mercy, full late scaling.
        layer: _isDeep(sim) ? 99 : layer,
      );
      break;
    case 'elite':
      final pool = _isDeep(sim)
          ? _deepFoes(layer, elite: true)
          : _elitesFor(layer);
      combatBegin(
        sim,
        pool[sim.rng['combat']!.range(1, pool.length) - 1],
        true,
        events,
        layer: _isDeep(sim) ? 99 : layer,
      );
      break;
    case 'boss':
      combatBegin(sim, bossForRun(sim), false, events);
      break;
    case 'rest':
      sim.phase = 'rest';
      break;
    case 'shop':
      _openShop(sim, layer, events);
      break;
    case 'event':
      _openEvent(sim, events);
      break;
  }
}

// ---- rewards ---------------------------------------------------------------

void runChooseReward(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'reward' || sim.offers == null) {
    return _invalid(events, 'not_reward_phase');
  }
  final i = cmd['index'];
  final offers = sim.offers!;
  if (i is! int || i < 0 || i > offers.length) {
    return _invalid(events, 'no_such_offer');
  }
  if (i == 0) {
    _push(events, {'type': 'reward_skipped'});
  } else {
    final die = offers[i - 1];
    (sim.player['dice'] as List).add(die);
    _push(events, {'type': 'reward_chosen', 'die': die});
  }
  sim.offers = null;
  sim.phase = 'map';
}

// ---- rest + forge ----------------------------------------------------------

/// v0.90.0: what healing [amount] would actually restore right now — the
/// exact overheal cap of `_heal` with no mutation, never negative. Every UI
/// promise of a heal must come from here so it cannot drift from the sim.
int healPreview(Sim sim, int amount) {
  final hp = sim.player['hp'] as int, maxHp = sim.player['max_hp'] as int;
  var h = amount;
  if (hp + h > maxHp) h = maxHp - hp;
  if (h < 0) h = 0;
  return h;
}

/// v0.89.0: what `rest` would heal right now — the exact arithmetic of
/// [runRest] + `_heal` with no mutation, so the rest button can print the
/// real number instead of asking the player to do percentage math.
int restHealPreview(Sim sim) => healPreview(
  sim,
  (sim.player['max_hp'] as int) * 3 ~/ 10 + relicSum(sim, 'rest_bonus'),
);

void runRest(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'rest') return _invalid(events, 'not_rest_phase');
  final base = ((sim.player['max_hp'] as int) * 3) ~/ 10;
  final healed = _heal(sim, base + relicSum(sim, 'rest_bonus'));
  _push(events, {'type': 'rested', 'healed': healed, 'hp': sim.player['hp']});
  sim.phase = 'map';
}

/// cmd: `{ type:"forge", die:<pool index 1-based>, into:<die id> }`
void runForge(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'rest') return _invalid(events, 'not_rest_phase');
  final pool = sim.player['dice'] as List;
  final idx = cmd['die'];
  if (idx is! int || idx < 1 || idx > pool.length) {
    return _invalid(events, 'no_such_die');
  }
  final from = pool[idx - 1] as String;
  final resolved = resolveRunDie(sim.run, from);
  final into = cmd['into'];
  if (into is! String || !resolved.def.forgeTo.contains(into)) {
    return _invalid(events, 'illegal_forge');
  }
  if (resolved.custom && resolved.temperedFace! <= dieDef(into).size) {
    (sim.run!['custom_dice'] as Map)[from] = {
      'base': into,
      'face': resolved.temperedFace,
      'rune': resolved.rune,
      // v0.155.0: forging a deep-marked die keeps its depth.
      if (resolved.tier > 1) 'tier': resolved.tier,
    };
  } else {
    pool[idx - 1] = into;
    removeOrphanCustomDie(sim.run, from);
  }
  _push(events, {
    'type': 'forged',
    'from': resolved.baseId,
    'into': into,
    if (resolved.custom) 'custom': from,
  });
  sim.phase = 'map';
}

/// cmd: `{ type:"temper_face", die:1-based, face:natural face,
///          rune:"blade"|"aegis"|"surge"|"echo"|"mend"|"gilt" }`
void runTemperFace(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'rest') return _invalid(events, 'not_rest_phase');
  final pool = sim.player['dice'] as List;
  final idx = cmd['die'];
  if (idx is! int || idx < 1 || idx > pool.length) {
    return _invalid(events, 'no_such_die');
  }
  // v0.132.0 The Second Mark: two tempers per delve (was one, v7..v0.131).
  // Cap raises are replay-permissive: no recorded stream loses meaning, and
  // the golden bot tempers at most once by its own policy.
  if ((sim.run!['tempers_used'] as int? ?? 0) >= 2) {
    return _invalid(events, 'temper_used');
  }
  final rune = cmd['rune'];
  if (rune is! String || !faceRunes.contains(rune)) {
    return _invalid(events, 'unknown_rune');
  }
  final current = pool[idx - 1] as String;
  final resolved = resolveRunDie(sim.run, current);
  final face = cmd['face'];
  if (face is! int || face < 1 || face > resolved.def.size) {
    return _invalid(events, 'no_such_face');
  }
  // v0.155.0 The Deep Mark: marking the SAME face with the SAME rune again
  // deepens the mark to tier 2 in place — no new custom id, so recorded
  // streams keep their die identities. It still spends a temper and still
  // banks the rune (the forge work happened, Six Marks precedent). A mark
  // already deep rejects honestly rather than wasting the temper.
  if (resolved.custom &&
      resolved.temperedFace == face &&
      resolved.rune == rune) {
    if (resolved.tier >= 2) return _invalid(events, 'already_deep');
    (sim.run!['custom_dice'] as Map)[current] = {
      'base': resolved.baseId,
      'face': face,
      'rune': rune,
      'tier': 2,
    };
    sim.run!['tempers_used'] = (sim.run!['tempers_used'] as int? ?? 0) + 1;
    final marked = sim.run!['runes_tempered'] as List? ?? [];
    marked.add(rune);
    sim.run!['runes_tempered'] = marked;
    _push(events, {
      'type': 'face_tempered',
      'die': idx,
      'custom': current,
      'base': resolved.baseId,
      'face': face,
      'rune': rune,
      'tier': 2,
    });
    sim.phase = 'map';
    return;
  }
  final next = sim.run!['next_custom_die'] as int? ?? 1;
  final customId = 'custom_$next';
  (sim.run!['custom_dice'] as Map)[customId] = {
    'base': resolved.baseId,
    'face': face,
    'rune': rune,
  };
  pool[idx - 1] = customId;
  removeOrphanCustomDie(sim.run, current);
  sim.run!['next_custom_die'] = next + 1;
  sim.run!['tempers_used'] = (sim.run!['tempers_used'] as int? ?? 0) + 1;
  // v0.133.0 The Six Marks: the rune itself, recorded for the meta bank.
  // A die later lost still counts — the forge work happened.
  final marked = sim.run!['runes_tempered'] as List? ?? [];
  marked.add(rune);
  sim.run!['runes_tempered'] = marked;
  _push(events, {
    'type': 'face_tempered',
    'die': idx,
    'custom': customId,
    'base': resolved.baseId,
    'face': face,
    'rune': rune,
    'tier': 1,
  });
  sim.phase = 'map';
}

// ---- shop ------------------------------------------------------------------

void _openShop(Sim sim, int layer, List<Map<String, Object?>> events) {
  final ceiling = _offerCeiling(sim, layer);
  final loot = sim.rng['loot']!;
  final discount = relicSum(sim, 'shop_discount');
  int price(int base) => (base * (100 - discount)) ~/ 100;

  // 3 dice from diceOrder with tier <= ceiling. Picked WITH replacement —
  // duplicate stock is deliberate (buying two copies of the same die is
  // legitimate in a dice-builder), and switching to without-replacement now
  // would shift every seed's shop stream.
  final diePool = [
    if (_isDeep(sim)) ...deepDiceOrder,
    for (final id in diceOrder)
      if (dice[id]!.tier <= ceiling) id,
  ];
  final dieSlots = <Map<String, Object?>>[];
  for (var k = 0; k < 3 && diePool.isNotEmpty; k++) {
    final id = diePool[loot.range(1, diePool.length) - 1];
    dieSlots.add({
      'kind': 'die',
      'id': id,
      'price': price(20 + 8 * dieDef(id).tier),
      'sold': false,
    });
  }
  // 2 relics not yet owned.
  final relicPool = [
    for (final id in _isDeep(sim) ? deepRelicsOrder : relicsOrder)
      if (!ownsRelic(sim, id)) id,
  ];
  final relicSlots = <Map<String, Object?>>[];
  final relicPicks = List<String>.from(relicPool);
  for (var k = 0; k < 2 && relicPicks.isNotEmpty; k++) {
    final id = relicPicks.removeAt(loot.range(1, relicPicks.length) - 1);
    relicSlots.add({
      'kind': 'relic',
      'id': id,
      'price': price(55),
      'sold': false,
    });
  }
  // 1 heal (25% max hp).
  final healSlot = {
    'kind': 'heal',
    'id': 'heal',
    'amount': ((sim.player['max_hp'] as int) * 25) ~/ 100,
    'price': price(25),
    'sold': false,
  };
  final slots = <Map<String, Object?>>[...dieSlots, ...relicSlots, healSlot];
  sim.shop = {'slots': slots};
  sim.phase = 'shop';
  final ev = <String, Object?>{'type': 'shop_stocked', 'count': slots.length};
  for (var i = 0; i < slots.length; i++) {
    ev['s${i + 1}'] = slots[i]['id'];
  }
  _push(events, ev);
}

/// cmd: { type:"buy", slot:<1-based> }
void runBuy(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'shop' || sim.shop == null) {
    return _invalid(events, 'not_shop_phase');
  }
  final slots = sim.shop!['slots'] as List;
  final s = cmd['slot'];
  if (s is! int || s < 1 || s > slots.length) {
    return _invalid(events, 'no_such_slot');
  }
  final slot = slots[s - 1] as Map;
  if (slot['sold'] == true) return _invalid(events, 'already_sold');
  final price = slot['price'] as int;
  if ((sim.run!['gold'] as int) < price) {
    return _invalid(events, 'not_enough_gold');
  }
  sim.run!['gold'] = (sim.run!['gold'] as int) - price;
  _push(events, {
    'type': 'gold_spent',
    'amount': price,
    'total': sim.run!['gold'],
  });
  switch (slot['kind']) {
    case 'die':
      (sim.player['dice'] as List).add(slot['id']);
      break;
    case 'relic':
      _grantRelic(sim, slot['id'] as String, events);
      break;
    case 'heal':
      _heal(sim, slot['amount'] as int);
      break;
  }
  slot['sold'] = true;
  _push(events, {
    'type': 'bought',
    'slot': s,
    'kind': slot['kind'],
    'id': slot['id'],
  });
}

void runLeaveShop(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'shop') return _invalid(events, 'not_shop_phase');
  sim.shop = null;
  sim.phase = 'map';
  _push(events, {'type': 'left_shop'});
}

// ---- events ----------------------------------------------------------------

void _openEvent(Sim sim, List<Map<String, Object?>> events) {
  final seen = (sim.run!['seen_events'] as List).cast<String>();
  final deck = _isDeep(sim)
      ? [
          for (final id in deepEventsOrder)
            if (id != listeningDoor) id,
        ]
      : eventsOrder;
  final unseen = [
    for (final id in deck)
      if (!seen.contains(id)) id,
  ];
  final pool = unseen.isNotEmpty ? unseen : List<String>.from(deck);
  // A die that rang at the end of a fight opens the room that is on no map.
  final door = sim.run!['heard'] == true && !seen.contains(listeningDoor);
  final id = door
      ? listeningDoor
      : pool[sim.rng['shuffle']!.range(1, pool.length) - 1];
  seen.add(id);
  sim.event = id;
  sim.phase = 'event';
  final def = eventDef(id);
  final ev = <String, Object?>{
    'type': 'event_shown',
    'event': id,
    'options': def.options.length,
  };
  _push(events, ev);
}

/// cmd: { type:"event_choose", option:<1-based> }
void runEventChoose(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'event' || sim.event == null) {
    return _invalid(events, 'not_event_phase');
  }
  final def = eventDef(sim.event!);
  final o = cmd['option'];
  if (o is! int || o < 1 || o > def.options.length) {
    return _invalid(events, 'no_such_option');
  }
  final effects = def.options[o - 1].effects;
  // Validate gold cost up front (fair: never a hidden failure mid-apply).
  final goldDelta = (effects['gold'] as int?) ?? 0;
  if (goldDelta < 0 && (sim.run!['gold'] as int) + goldDelta < 0) {
    return _invalid(events, 'not_enough_gold');
  }
  // lose_random_die only legal while pool > 3.
  if (effects['lose_random_die'] == 1 &&
      (sim.player['dice'] as List).length <= 3) {
    return _invalid(events, 'pool_too_small');
  }
  _applyEventEffects(sim, effects, events);
  sim.event = null;
  sim.phase = 'map';
  _push(events, {'type': 'event_resolved', 'event': def.id, 'option': o});
}

void _applyEventEffects(
  Sim sim,
  Map<String, Object> effects,
  List<Map<String, Object?>> events,
) {
  final loot = sim.rng['loot']!;
  final shuffle = sim.rng['shuffle']!;
  // Deterministic effect order (contract §4).
  final gold = (effects['gold'] as int?) ?? 0;
  if (gold != 0) {
    if (gold > 0) {
      _gainGold(sim, gold, events, 'event');
    } else {
      sim.run!['gold'] = (sim.run!['gold'] as int) + gold;
      _push(events, {
        'type': 'gold_spent',
        'amount': -gold,
        'total': sim.run!['gold'],
      });
    }
  }
  final goldAfter = (effects['gold_after'] as int?) ?? 0;
  if (goldAfter > 0) _gainGold(sim, goldAfter, events, 'event');
  final hp = (effects['hp'] as int?) ?? 0;
  if (hp < 0) {
    var v = (sim.player['hp'] as int) + hp;
    if (v < 1) v = 1; // events never kill (fair-death pillar)
    sim.player['hp'] = v;
    _push(events, {'type': 'hp_lost', 'amount': -hp, 'hp': v});
  } else if (hp > 0) {
    final h = _heal(sim, hp);
    _push(events, {'type': 'healed', 'amount': h, 'hp': sim.player['hp']});
  }
  final maxHp = (effects['max_hp'] as int?) ?? 0;
  if (maxHp != 0) {
    var m = (sim.player['max_hp'] as int) + maxHp;
    if (m < 10) m = 10;
    sim.player['max_hp'] = m;
    if ((sim.player['hp'] as int) > m) sim.player['hp'] = m;
    if (maxHp > 0) sim.player['hp'] = (sim.player['hp'] as int) + maxHp;
    _push(events, {'type': 'max_hp_changed', 'amount': maxHp, 'max_hp': m});
  }
  final healPct = (effects['heal_pct'] as int?) ?? 0;
  if (healPct > 0) {
    final h = _heal(sim, ((sim.player['max_hp'] as int) * healPct) ~/ 100);
    _push(events, {'type': 'healed', 'amount': h, 'hp': sim.player['hp']});
  }
  final embers = (effects['embers'] as int?) ?? 0;
  if (embers > 0) {
    sim.run!['embers'] = (sim.run!['embers'] as int) + embers;
    _push(events, {
      'type': 'embers_gained',
      'amount': embers,
      'total': sim.run!['embers'],
    });
  }
  if (effects['lose_random_die'] == 1) {
    final pool = sim.player['dice'] as List;
    final idx = shuffle.range(1, pool.length);
    final lost = pool.removeAt(idx - 1);
    final base = resolveRunDie(sim.run, lost as String).baseId;
    removeOrphanCustomDie(sim.run, lost);
    _push(events, {'type': 'die_lost', 'die': base});
  }
  final gainDie = effects['gain_die'] as String?;
  if (gainDie != null) {
    (sim.player['dice'] as List).add(gainDie);
    _push(events, {'type': 'die_gained', 'die': gainDie});
  }
  final grt = (effects['gain_random_die'] as int?) ?? 0;
  if (grt > 0) {
    final pool = [
      for (final id in diceOrder)
        if (dice[id]!.tier <= grt) id,
    ];
    final id = pool[loot.range(1, pool.length) - 1];
    (sim.player['dice'] as List).add(id);
    _push(events, {'type': 'die_gained', 'die': id});
  }
  final debtFights = (effects['debt_fights'] as int?) ?? 0;
  if (debtFights > 0) {
    sim.run!['debt'] = <String, Object?>{
      'fights': debtFights,
      'attack': effects['debt_attack'],
    };
    _push(events, {
      'type': 'contract_signed',
      'fights': debtFights,
      'attack': effects['debt_attack'],
    });
  }
  final memory = (effects['memory'] as int?) ?? 0;
  if (memory > 0) {
    final held = (sim.run!['memories'] as List?) ?? <int>[];
    if (!held.contains(memory)) held.add(memory);
    sim.run!['memories'] = held;
    _push(events, {'type': 'memory_found', 'memory': memory});
  }
  if (effects['gain_deep_relic'] == 1) _grantDeepRelic(sim, events);
  if (effects['gain_random_relic'] == 1) {
    final pool = [
      for (final id in relicsOrder)
        if (!ownsRelic(sim, id)) id,
    ];
    if (pool.isEmpty) {
      sim.run!['embers'] = (sim.run!['embers'] as int) + 15;
      _push(events, {
        'type': 'embers_gained',
        'amount': 15,
        'total': sim.run!['embers'],
        'source': 'relic_fallback',
      });
    } else {
      _grantRelic(sim, pool[loot.range(1, pool.length) - 1], events);
    }
  }
}

/// A relic from the city, or embers once every one is owned.
void _grantDeepRelic(Sim sim, List<Map<String, Object?>> events) {
  final pool = [
    for (final id in deepRelicsOrder)
      if (!ownsRelic(sim, id)) id,
  ];
  if (pool.isEmpty) {
    sim.run!['embers'] = (sim.run!['embers'] as int) + 15;
    _push(events, {
      'type': 'embers_gained',
      'amount': 15,
      'total': sim.run!['embers'],
      'source': 'relic_fallback',
    });
    return;
  }
  _grantRelic(
    sim,
    pool[sim.rng['loot']!.range(1, pool.length) - 1],
    events,
  );
}

// ---------------------------------------------------------------------------
// post hook — called by sim.dart after EVERY dispatched command
// ---------------------------------------------------------------------------

void runPost(Sim sim, List<Map<String, Object?>> events) {
  final outcome = sim.combatOver;
  if (outcome == null) return;
  sim.combatOver = null;
  sim.turnsTotal += sim.turn;
  final map = sim.map!;
  final node = (map['nodes'] as Map)['${map['position']}'] as Map;
  final run = sim.run!;
  final layer = node['layer'] as int;
  if (outcome == 'won') {
    run['fights_won'] = (run['fights_won'] as int) + 1;
    final isBoss = node['kind'] == 'boss';
    // Gold + embers payouts with relic bonuses.
    var gold = _rollGold(sim) + relicSum(sim, 'gold_bonus');
    if (isBoss) gold += 30;
    // v0.49.0 The Shorter Road: purses run heavier on the shorter climb —
    // fight gold x1.5 (rounded), so roughly six floors of fights still fund
    // the shop arc the build needs before the door. Gold is in-run only;
    // ember payouts are untouched (fewer fights already pay fewer embers,
    // stated plainly — no multipliers, spec §Ethics).
    if (sim.hasMutator('short_road')) gold = (gold * 1.5).round();
    _gainGold(sim, gold, events, 'fight');
    var embers = _rollEmbers(sim) + relicSum(sim, 'ember_bonus');
    if (isBoss) embers += 40;
    // Difficulty (v0.3.2): fight payouts scale with the risk taken. Shown
    // honestly on the title-screen selector — no hidden math (§Ethics).
    final difficulty = run['difficulty'] as String? ?? 'normal';
    if (difficulty == 'easy') embers = (embers * 0.75).round();
    if (difficulty == 'hard') embers = (embers * 1.25).round();
    run['embers'] = (run['embers'] as int) + embers;
    // heal_after_fight relic.
    final hf = relicSum(sim, 'heal_after_fight');
    if (hf > 0) {
      final h = _heal(sim, hf);
      if (h > 0) {
        _push(events, {
          'type': 'healed',
          'amount': h,
          'hp': sim.player['hp'],
          'source': 'relic',
        });
      }
    }
    // Seeds grow in the dark, one size for every fight you walk out of.
    final pool = sim.player['dice'] as List;
    for (var i = 0; i < pool.length; i++) {
      final id = pool[i] as String;
      final rd = resolveRunDie(run, id);
      final next = rd.def.mods['grows_to'] as String?;
      if (next == null) continue;
      if (rd.custom) {
        ((run['custom_dice'] as Map)[id] as Map)['base'] = next;
      } else {
        pool[i] = next;
      }
      _push(events, {'type': 'die_grew', 'die': i + 1, 'into': next});
    }
    if (_isDeep(sim) && node['kind'] == 'elite') _grantDeepRelic(sim, events);
    if (isBoss) {
      sim.phase = 'run_won';
      _push(events, {
        'type': 'run_won',
        'embers': run['embers'],
        'fights_won': run['fights_won'],
        'turns_total': sim.turnsTotal,
        'gold': run['gold'],
        if (_isDeep(sim)) 'fathom': run['deep'],
      });
    } else {
      // v7 keystone offering: the delver picks ONE run-long rule after their
      // first won fight, before that fight's reward. Early on purpose —
      // keystones reward a PATTERN of play, so knowing yours shapes every
      // later pick. Drawn from the `offer` stream, whose only other consumer
      // is start_run, so no other stream shifts.
      final owned = (run['keystones'] as List?)?.cast<String>() ?? const [];
      if (owned.isEmpty && run['keystone_offered'] != true) {
        run['keystone_offered'] = true;
        final pool = List<String>.from(keystonesOrder);
        final picks = <String>[];
        for (var k = 0; k < 3 && pool.isNotEmpty; k++) {
          picks.add(pool.removeAt(sim.rng['offer']!.range(1, pool.length) - 1));
        }
        sim.keystoneOffers = picks;
        sim.phase = 'keystone';
        _push(events, {
          'type': 'keystone_offered',
          'k1': picks[0],
          'k2': picks.length > 1 ? picks[1] : null,
          'k3': picks.length > 2 ? picks[2] : null,
        });
        return;
      }
      _offerReward(sim, node, layer, events);
    }
  } else {
    // "lost": death ledger keeps half the embers + a fair-death insight.
    // Ember floor (v0.3.1 F8, fair-death pillar): every death banks at least
    // 5 + the layer reached, so even a node-one death pays something.
    final kept = (run['embers'] as int) ~/ 2;
    final floor = 5 + layer;
    run['embers'] = kept > floor ? kept : floor;
    final bucket = insightBucket(
      layer,
      node['kind'] == 'boss',
      bossId: bossForSeed(sim.runSeed),
    );
    final lines = _isDeep(sim) ? deepInsights : insights[bucket]!;
    final insight = lines[sim.rng['loot']!.range(1, lines.length) - 1];
    run['insight'] = insight;
    sim.phase = 'run_lost';
    _push(events, {
      'type': 'run_lost',
      'embers': run['embers'],
      'fights_won': run['fights_won'],
      'layer': layer,
      'gold': run['gold'],
      'insight': insight,
    });
  }
}

/// cmd: { type:"choose_keystone", index:<1..3, or 0 to decline> } — the one
/// keystone pick of the run. Declining is a real option (§Ethics: no forced
/// choice), and either way the fight's reward follows immediately.
void runChooseKeystone(Sim sim, Map cmd, List<Map<String, Object?>> events) {
  if (sim.phase != 'keystone' || sim.keystoneOffers == null) {
    return _invalid(events, 'not_keystone_phase');
  }
  final index = cmd['index'];
  final picks = sim.keystoneOffers!;
  if (index is! int || index < 0 || index > picks.length) {
    return _invalid(events, 'no_such_keystone');
  }
  final run = sim.run!;
  if (index == 0) {
    _push(events, {'type': 'keystone_declined'});
  } else {
    final id = picks[index - 1];
    final owned = ((run['keystones'] as List?)?.cast<String>() ?? const [])
        .toList();
    if (owned.length >= keystoneCap) {
      return _invalid(events, 'keystone_cap_reached');
    }
    owned.add(id);
    run['keystones'] = owned;
    _push(events, {'type': 'keystone_taken', 'keystone': id});
  }
  sim.keystoneOffers = null;
  final map = sim.map!;
  final node = (map['nodes'] as Map)['${map['position']}'] as Map;
  _offerReward(sim, node, node['layer'] as int, events);
}

/// The post-fight die reward, shared by the direct path and the path that
/// resumes after a keystone pick.
void _offerReward(
  Sim sim,
  Map node,
  int layer,
  List<Map<String, Object?>> events,
) {
  // Reward offers were pre-resolved at start_run from the `offer` stream
  // and telegraphed on the map node (m4 §5) — serve them verbatim so the
  // preview is honest. Fallback (never expected) keeps old behavior.
  var offers = (node['offers'] as List?)?.cast<String>().toList();
  if (offers == null || offers.isEmpty) {
    final ceiling = _offerCeiling(sim, layer);
    final poolIds = [
      for (final id in diceOrder)
        if (dice[id]!.tier <= ceiling) id,
    ];
    final count = sim.rng['loot']!.range(2, 3);
    final pool = List<String>.from(poolIds);
    offers = <String>[];
    for (var k = 0; k < count && pool.isNotEmpty; k++) {
      offers.add(pool.removeAt(sim.rng['loot']!.range(1, pool.length) - 1));
    }
  }
  sim.offers = offers;
  sim.phase = 'reward';
  _push(events, {
    'type': 'reward_offered',
    'o1': offers[0],
    'o2': offers.length > 1 ? offers[1] : null,
    if (offers.length > 2) 'o3': offers[2],
  });
}
