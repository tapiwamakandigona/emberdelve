import '../data/dice.dart';

/// A hunt is a parallel score challenge. Nothing here changes the roll stream,
/// the reward table, or whether the combat engine permits an action.
enum Oath {
  fang('Glass Fang', 'Land exact kills', 2),
  shield('Mirror Shell', 'Fully block incoming hits', 3),
  moth('Cinder Moth', 'Ignite foes with triples', 4);

  final String title, task;
  final int target;
  const Oath(this.title, this.task, this.target);
  bool accepts(Map e) => switch (this) {
    Oath.fang => e['type'] == 'exact_kill',
    Oath.shield =>
      e['type'] == 'enemy_attacked' &&
          e['damage'] == 0 &&
          (e['blocked'] as int? ?? 0) > 0,
    Oath.moth => e['type'] == 'burn_applied',
  };
  String get bestKey => 'oath_${name}_best';
  bool mastered(Map<String, int> stats) => (stats[bestKey] ?? 0) >= target;
}

int huntDay(DateTime local) => DateTime.utc(
  local.year,
  local.month,
  local.day,
).difference(DateTime.utc(2026)).inDays;
Oath featured(int day) => Oath.values[day % Oath.values.length];

class Hunt {
  Hunt(this.day) : relic = featured(day);
  final int day;
  Oath relic;
  bool eligible = false;
  bool awake = false;
  bool bottled = false;
  bool wild = false, spent = false, played = false;
  int charged = 0, bonus = 0, bankLevel = 0, best = 0, openingBlock = 0;
  String chain = '';
  void clearHand() {
    spent = false;
    played = false;
    charged = 0;
    bonus = 0;
    openingBlock = 0;
    chain = '';
  }

  int marks = 0;
  bool sealed = false;
  bool earned = false;
  int get score => marks * (relic == featured(day) ? 2 : 1);
  void observe(Iterable<Map> events, bool boss) {
    for (final e in events) {
      if (e['type'] == 'encounter_started') sealed = true;
      if (relic.accepts(e)) marks += boss ? 2 : 1;
    }
  }

  void bank(Map<String, int> stats) {
    earned = marks >= relic.target && !relic.mastered(stats);
    if (marks > (stats[relic.bestKey] ?? 0)) stats[relic.bestKey] = marks;
    if (score > (stats['hunt_record'] ?? 0)) stats['hunt_record'] = score;
    if (marks >= relic.target &&
        relic == featured(day) &&
        day > (stats['hunt_last'] ?? -100000)) {
      stats['hunt_days'] = (stats['hunt_days'] ?? 0) + 1;
      stats['hunt_last'] = day;
    }
  }

  Map<String, Object> save() => {
    'day': day,
    'id': relic.name,
    'marks': marks,
    'sealed': sealed,
    'eligible': eligible,
    'awake': awake,
    'bottled': bottled,
    if (wild) ...{
      'wild': true,
      'spent': spent,
      'played': played,
      'charged': charged,
      'bonus': bonus,
      'bankLevel': bankLevel,
      'best': best,
      'chain': chain,
      'openingBlock': openingBlock,
    },
  };
  static Hunt? restore(Object? data) {
    if (data is! Map || data['day'] is! int) return null;
    for (final relic in Oath.values) {
      if (relic.name == data['id']) {
        return Hunt(data['day'] as int)
          ..wild =
              data['wild'] == true &&
              data['eligible'] == true &&
              data['awake'] == true
          ..charged = data['charged'] as int? ?? 0
          ..played = data['played'] == true
          ..spent = data['spent'] == true
          ..bonus = data['bonus'] as int? ?? 0
          ..best = data['best'] as int? ?? 0
          ..bankLevel = (data['bankLevel'] as int? ?? 0).clamp(0, 3)
          ..openingBlock = data['openingBlock'] as int? ?? 0
          ..chain = data['chain'] as String? ?? ''
          ..bottled = data["bottled"] == true
          ..eligible = data["eligible"] == true
          ..awake = data["awake"] == true && data["eligible"] == true
          ..relic = relic
          ..marks = data['marks'] as int? ?? 0
          ..sealed = data['sealed'] == true;
      }
    }
    return null;
  }
}

/// Compare like-sized dice by the mean of their printed faces and modifiers.
/// Specialised dice retain their printed advantage for their one useful verb.
int rewardIndex(List<String> offers) {
  double value(DieDef d) {
    final m = d.mods;
    final floor = m['min_value'] as int? ?? 1;
    final bonus =
        (m['attack_bonus'] as int? ?? 0) + (m['block_bonus'] as int? ?? 0);
    final restricted = m['attack_only'] == true || m['block_only'] == true;
    return (floor * (floor - 1) / 2 + (m['on_max_bonus'] as int? ?? 0)) /
            d.size +
        bonus / 2 +
        (restricted ? 0 : .01);
  }

  int best = 0;
  for (int i = 1; i < offers.length; i++) {
    final a = dieDef(offers[i]), b = dieDef(offers[best]);
    if (a.size > b.size || a.size == b.size && value(a) > value(b)) best = i;
  }
  return best;
}

void recordFights(Map<String, int> stats, Iterable<Map> events) {
  void add(String key, int amount) {
    if (amount > 0) stats[key] = (stats[key] ?? 0) + amount;
  }

  for (final e in events) {
    final type = e['type'];
    if (const {
      'damage_dealt',
      'burn_tick',
      'splash_damage',
      'thorns_dealt',
    }.contains(type)) {
      final actual = (e['amount'] as int) - (e['blocked'] as int? ?? 0);
      final hp = e['enemy_hp'] as int? ?? 0;
      add('damage_dealt', actual + (hp < 0 ? hp : 0));
      if (type == 'damage_dealt' && actual > (stats['biggest_hit'] ?? 0)) {
        stats['biggest_hit'] = actual;
      }
    } else if (type == 'block_gained' && e['source'] != 'relic') {
      add('block_gained', e['amount'] as int);
    } else if (const {
      'combo_pair',
      'combo_triple',
      'combo_straight',
    }.contains(type)) {
      add('combos_rolled', 1);
    } else if (type == 'encounter_won') {
      add('fights_won', 1);
    }
  }
}
