import 'hunt.dart';
import '../sim/sim.dart';

extension Gift on Oath {
  String get power => switch (this) {
    Oath.fang => 'Break 5 guard each turn, or 10 at half foe HP or less.',
    Oath.shield => 'Fully block a hit to start next turn with 4 extra block.',
    Oath.moth =>
      'Burn ticks grant a free reroll. Already free? Gain 4 block instead.',
  };
}

typedef Act = ({String name, String tip, List<Map<String, Object?>> moves});

/// Amounts inherit difficulty scaling from the encounter's strongest attack.
Act? secondAct(Map foe) {
  final pattern = foe['pattern'] as List;
  int peak = 1;
  for (final m in pattern) {
    if (m['kind'] == 'block' || m['kind'] == 'counter') continue;
    final n = m['amount'] as int;
    if (n > peak) peak = n;
  }
  int scale(double factor) => (peak * factor).round().clamp(1, 999);
  Map<String, Object?> hit(double f) => {'kind': 'attack', 'amount': scale(f)};
  Map<String, Object?> guard(double f) => {'kind': 'block', 'amount': scale(f)};
  Map<String, Object?> clash(double f, double b) => {
    'kind': 'attack_block',
    'amount': scale(f),
    'block': scale(b),
  };
  Map<String, Object?> charge(double f, double t) => {
    'kind': 'charge',
    'amount': scale(f),
    'threshold': scale(t),
  };
  Map<String, Object?> counter(double f) => {
    'kind': 'counter',
    'amount': scale(f),
  };
  return switch (foe['id']) {
    'ember_tyrant' => (
      name: 'Kingsfall',
      tip:
          'Break the execution with dice damage. Save block for the backswing.',
      moves: [charge(1.45, .72), hit(1.05), guard(.55)],
    ),
    'ashen_colossus' => (
      name: 'Landslide',
      tip: 'The shell splits. Two blows land before it can rebuild.',
      moves: [hit(.85), hit(1.1), guard(.45)],
    ),
    'pyre_matriarch' => (
      name: 'Broodfire',
      tip: 'A thorny nest. Use a few large dice during counter stance.',
      moves: [counter(.09), hit(1.12), hit(.87)],
    ),
    'cinder_hierophant' => (
      name: 'Litany',
      tip: 'Two chants. The second is harder to silence.',
      moves: [charge(1.12, .49), charge(1.38, .76), clash(.78, .35)],
    ),
    'the_bellows' => (
      name: 'Backdraft',
      tip: 'Build a big hit for the exhale after guard.',
      moves: [guard(.45), charge(1.6, .55), hit(.92)],
    ),
    'ashfall_twins' => (
      name: 'Crossfire',
      tip: 'One twin guards the other. Keep a heavy die for the riposte.',
      moves: [clash(.86, .52), counter(.12), hit(1.17)],
    ),
    'slag_regent' => (
      name: 'Iron Tithe',
      tip: 'Two walls of slag, then a single exposed strike.',
      moves: [clash(.7, .68), clash(.84, .42), hit(1.08)],
    ),
    'hearthless_king' => (
      name: 'Long Night',
      tip: 'Survive the frost, then break the thaw before the counter.',
      moves: [hit(1.12), charge(1.35, .64), counter(.1)],
    ),
    _ => null,
  };
}

/// Campaign-only intermission. The previous intent and all its consequences
/// have resolved. Install the next pattern before the new hand is shown.
String? awakenTurn(
  Sim sim,
  Oath oath,
  List<Map<String, Object?>> events, {
  bool wildfire = false,
}) {
  if (!events.any((e) => e['type'] == 'turn_started')) return null;
  final foe = sim.enemy;
  if (foe == null) return null;
  final low = (foe['hp'] as int) * 2 <= (foe['max_hp'] as int);
  String? notice;
  if (foe['boss'] == true &&
      (low || (wildfire && sim.turn >= 2)) &&
      foe['act'] == null) {
    final act = secondAct(foe);
    if (act != null) {
      foe['act'] = act.name;
      foe['act_tip'] = act.tip;
      foe['pattern'] = act.moves;
      foe['pattern_index'] = 1;
      foe['intent'] = Map<String, Object?>.from(act.moves.first);
      foe['charge_taken'] = 0;
      for (final e in events) {
        if (e['type'] == 'intent_shown') {
          e
            ..remove('block')
            ..remove('threshold')
            ..addAll(act.moves.first);
        }
      }
      notice = 'Phase II • ${act.name}';
    }
  }
  final player = sim.player;
  // Smaller pools can shelter in the rubble raised by the Colossus.
  // Calculate before Fang so its guard break never consumes the cover.
  if (foe['id'] == 'ashen_colossus' && player['dice'] is List) {
    final cover = rubbleCover(
      (player['dice'] as List).length,
      foe['block'] as int,
    );
    if (cover > 0) {
      player['block'] = (player['block'] as int) + cover;
      notice ??= 'Rubble • +$cover block';
    }
  }
  switch (oath) {
    case Oath.fang:
      final amount = (foe['block'] as int).clamp(0, low ? 10 : 5);
      if (amount > 0) {
        foe['block'] = (foe['block'] as int) - amount;
        notice ??= 'Glass Fang • Broke $amount guard';
      }
    case Oath.shield:
      if (events.any(oath.accepts)) {
        player['block'] = (player['block'] as int) + 4;
        notice ??= 'Mirror Shell • +4 block';
      }
    case Oath.moth:
      if (events.any((e) => e['type'] == 'burn_tick')) {
        if (player['free_reroll'] == true) {
          player['block'] = (player['block'] as int) + 4;
          return notice ?? 'Cinder Moth • +4 block';
        }
        player['free_reroll'] = true;
        notice ??= 'Cinder Moth • Free reroll';
      }
  }
  return notice;
}

int rubbleLimit(int dice) => (8 - dice).clamp(0, 3) * 4;
int rubbleCover(int dice, int guard) =>
    (guard ~/ 2).clamp(0, rubbleLimit(dice));
