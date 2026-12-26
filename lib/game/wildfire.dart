import 'dart:math';
import '../sim/sim.dart';
import '../sim/combos.dart';
import 'hunt.dart';

typedef Spark = ({String name, String rule, int power});

/// Face patterns have different values for different delvers. All reads
/// come from the visible hand, after floors and risky reroll penalties.
Spark signature(
  String id,
  List<int> faces, {
  int block = 0,
  int gold = 0,
  int hp = 0,
  int maxHp = 0,
  int burn = 0,
  bool rerolled = false,
  int maxima = 0,
}) {
  final freq = <int, int>{};
  for (final v in faces) {
    freq[v] = (freq[v] ?? 0) + 1;
  }
  final groups = freq.values;
  final pairs = groups.where((n) => n >= 2).length;
  final single = groups.where((n) => n == 1).length;
  final high = faces.fold(0, max);
  final low = faces.isEmpty ? 0 : faces.reduce(min);
  final straight = detectCombos(faces).straight?.length ?? 0;
  final even = faces.where((v) => v.isEven).length;
  final odd = faces.length - even;
  final ones = freq[1] ?? 0;
  Spark skill(String name, String rule, int n) =>
      (name: name, rule: rule, power: n.clamp(0, 12));
  return switch (id) {
    'kindler' => skill('Flashpoint', '+2 per burning stack', burn * 2),
    'warden' => skill(
      'Shield engine',
      '+3 per matching group, plus opening block',
      pairs * 3 + block,
    ),
    'gambler' => skill(
      'Snake eyes',
      '+3 per one. Twice that after rerolling',
      ones * (rerolled ? 6 : 3),
    ),
    'ascetic' => skill(
      'Empty fist',
      '+2 per unique single in hands of six or fewer',
      faces.length <= 6 ? single * 2 : 0,
    ),
    'peddler' => skill(
      'Guild cut',
      '+1 per ten gold if you roll a pair',
      pairs > 0 ? gold ~/ 10 : 0,
    ),
    'tinker' => skill(
      'Clockwork',
      '+2 per even die after rerolling',
      rerolled ? even * 2 : 0,
    ),
    'flintwright' => skill(
      'Splinter',
      '+3 per repeated face beyond the first',
      3 * (faces.length - freq.length),
    ),
    'runesmith' => skill(
      'Runic ladder',
      '+2 per step of a straight',
      straight * 2,
    ),
    'bearer' => skill(
      'Titan grip',
      'Highest value if it reaches eight',
      high >= 8 ? high : 0,
    ),
    'mender' => skill(
      'Red thread',
      '+1 per two missing HP, plus matching groups',
      (maxHp - hp) ~/ 2 + pairs,
    ),
    'shieldwright' => skill(
      'Rampart',
      '+2 per even die with three or more evens',
      even >= 3 ? even * 2 : 0,
    ),
    'gilder' => skill('Mint mark', '+4 per max face', maxima * 4),
    'cutler' => skill(
      'Knife edge',
      'Highest minus lowest if both are singles',
      single > 1 && freq[low] == 1 && freq[high] == 1 ? high - low : 0,
    ),
    'collier' => skill(
      'Coal seam',
      '+2 per die showing one or two',
      2 * (ones + (freq[2] ?? 0)),
    ),
    'stoker' => skill(
      'Backfire',
      '+3 per odd die while burning a foe',
      burn > 0 ? odd * 3 : 0,
    ),
    'hearthkeeper' => skill(
      'Home fire',
      '+6 when a pair and straight coexist',
      pairs > 0 && straight > 0 ? 6 : 0,
    ),
    'hedger' => skill(
      'Split bet',
      '+3 per odd/even duo with counts within one',
      (odd - even).abs() <= 1 ? min(odd, even) * 3 : 0,
    ),
    'miller' => skill(
      'Millstone',
      '+5 per matching group when the high die is seven or more',
      high >= 7 ? pairs * 5 : 0,
    ),
    'brewster' => skill(
      'Distill',
      '+2 per distinct value after a reroll',
      rerolled ? freq.length * 2 : 0,
    ),
    'lamplighter' => skill(
      'Beacon',
      '+3 per step of a straight with a max face',
      maxima > 0 ? straight * 3 : 0,
    ),
    'farrier' => skill(
      'Horseshoe',
      '+4 per six or seven',
      4 * ((freq[6] ?? 0) + (freq[7] ?? 0)),
    ),
    'glover' => skill(
      'Second skin',
      '+6 per exact pair, triples do not count',
      6 * groups.where((n) => n == 2).length,
    ),
    'sounder' => skill(
      'Answer',
      '+4 per die sharing the highest face',
      (freq[high] ?? 0) > 1 ? 4 * freq[high]! : 0,
    ),
    _ => skill('Spark', '', 0),
  };
}

String catalyst(Oath oath) => switch (oath) {
  Oath.fang => 'Roll a maximum',
  Oath.shield => 'Match two different groups',
  Oath.moth => 'Roll a triple',
};

/// Spill a large defensive charge into burn. Apply to both live and
/// forecast states, only after a legal assignment. This is not a triple.
void vent(Sim s, int bonus) {
  if (bonus < 8 || s.enemy == null) return;
  final foe = s.enemy!;
  foe['burn'] = (foe['burn'] as int? ?? 0) + 3;
}

/// A boss gets one turn of visible guard. Never truncate damage or
/// interrupt an assignment, even a turn-one kill.
int crownGuard(int hp, Oath oath) =>
    max(0, hp ~/ 4 - (oath == Oath.fang ? 5 : 0));

/// Bonuses belong to specific faces, including on a reroll. Never
/// transfer a high die's reward to another die after it was spent.
typedef Harmony = ({int furnace, int chorus, int spire});
Harmony harmony(ComboResult combo) => (
  furnace: combo.triples.any((t) => t.dice.length >= 4) ? 6 : 0,
  chorus: combo.hasTriple && combo.pairs.isNotEmpty ? 2 : 0,
  spire: (combo.straight?.length ?? 0) >= 5 ? 4 : 0,
);

/// Apply only after the engine rebuilds combo_bonus. The planner, live
/// resolution and resumed saves all see the same per-die totals.
void wildfire(Sim s, Hunt h, List<Map<String, Object?>> events) {
  if (!h.wild || !h.awake) return;
  bool has(String type) => events.any((e) => e['type'] == type);
  if (has('encounter_started')) {
    h.clearHand();
    final boss = s.enemy;
    if (boss != null && boss['boss'] == true) {
      boss['block'] =
          (boss['block'] as int) + crownGuard(boss['max_hp'] as int, h.relic);
    }
  }
  for (final e in events) {
    if (e['type'] == 'die_assigned') {
      h.played = true;
      if (e['die'] == h.charged) {
        if (e['action'] == 'block') vent(s, h.bonus);
        h.best = max(h.best, h.bonus);
        h.spent = true;
        h.bankLevel = 0;
        h.charged = 0;
      }
    }
  }
  if (has('turn_started') || has('encounter_won') || has('encounter_lost')) {
    if (h.played && h.charged > 0 && !h.spent && !has('encounter_lost')) {
      h.bankLevel = min(3, h.bankLevel + 1);
    }
    h.clearHand();
    return;
  }
  final reroll = has('risky_reroll') || has('reroll_used');
  if (!has('dice_rolled') && !reroll) return;

  final p = s.player;
  final faces = (p['rolled'] as List).cast<int>();
  final assigned = p['assigned'] as Map;
  final maxima = (p['rolled_max'] as List).where((v) => v == true).length;
  final combo = detectCombos(faces);
  final chord = harmony(combo);
  final bonus = (p['combo_bonus'] as List).cast<int>();
  if (chord.chorus > 0) {
    for (final pair in combo.pairs) {
      for (final die in pair.dice) {
        bonus[die - 1] += chord.chorus;
      }
    }
  }
  if (chord.spire > 0) {
    bonus[faces.indexOf(combo.straight!.high)] += chord.spire;
  }
  if (h.spent) return;
  if (!reroll) h.openingBlock = p['block'] as int;
  final skill = signature(
    s.run!['character'] as String,
    faces,
    block: h.openingBlock,
    gold: s.run!['gold'] as int,
    hp: p['hp'] as int,
    maxHp: p['max_hp'] as int,
    burn: s.enemy!['burn'] as int,
    rerolled: reroll,
    maxima: maxima,
  );
  final doubleOath = switch (h.relic) {
    Oath.fang => maxima > 0,
    Oath.shield => combo.pairs.length + combo.triples.length >= 2,
    Oath.moth => combo.hasTriple,
  };
  final nova = combo.hasStraight && combo.hasTriple;
  final factor = (1 << h.bankLevel) * (doubleOath ? 2 : 1) * (nova ? 2 : 1);
  int target = 0;
  for (int i = 0; i < faces.length; i++) {
    if (assigned.containsKey('${i + 1}')) continue;
    if (target == 0 || faces[i] < faces[target - 1]) target = i + 1;
  }
  h.charged = 0;
  h.bonus = 0;
  h.chain = '';
  final base = min(12, skill.power + chord.furnace);
  if (base == 0 || target == 0) return;
  final source = chord.furnace == 0
      ? skill.name
      : skill.power == 0
      ? 'Furnace'
      : '${skill.name} + Furnace';
  h.charged = target;
  h.bonus = min(96, base * factor);
  h.chain =
      '$source $base${doubleOath ? " ×2 oath" : ""}${nova ? " ×2 nova" : ""}${h.bankLevel > 0 ? " ×${1 << h.bankLevel} bank" : ""}';
  if (base * factor > h.bonus) h.chain += ' (cap 96)';
  bonus[target - 1] += h.bonus;
}
