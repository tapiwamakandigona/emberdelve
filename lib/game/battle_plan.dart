import '../sim/sim.dart';
import '../sim/assignment.dart';
import '../sim/combat.dart' show echoAfterKeep, keepCap, keptCount;
import 'wildfire.dart';

typedef PlannedMove = ({int die, String action, int value, int bonus});

/// Only the current hand is playable. The projection never exposes a future
/// roll, reward or enemy move. No controller, save or audio callbacks run.
class BattlePlan {
  final int charged, chargeBonus;
  BattlePlan(Sim source, {this.charged = 0, this.chargeBonus = 0})
    : initial = source.snapshot(),
      stamp = source.stateHash() {
    hand = Sim.restore(initial);
    _forecast();
  }
  final Map<String, Object?> initial;
  final int stamp;
  late Sim hand;
  final moves = <PlannedMove>[];
  bool finished = false;
  bool kills = false;
  int carried = 0;
  int get keystoneBonus => moves.fold<int>(0, (a, b) => a + b.bonus);
  late int afterHp;
  late int foeHp;
  late int endFoeHp;
  int get life => hand.player['hp'] as int;
  int get shield => hand.player['block'] as int? ?? 0;
  List<int> get dice => (initial['player'] as Map)['rolled'].cast<int>();
  bool spent(int die) =>
      (hand.player['assigned'] as Map).containsKey('$die') ||
      moves.any((m) => m.die == die);
  int? value(int die, String action) {
    if (finished || die < 1 || die > dice.length || spent(die)) return null;
    final resolution = resolveAssignment(
      player: hand.player,
      enemy: hand.enemy!,
      run: hand.run,
      die: die,
      action: action,
    );
    return resolution.allowed ? resolution.value : null;
  }

  bool get canKeep =>
      !finished &&
      keepCap(hand) > 0 &&
      hand.enemy != null &&
      keptCount(hand) < keepCap(hand);

  /// Echo the die would carry into the next hand, or null if it cannot wait.
  int? keepValue(int die) =>
      !canKeep || spent(die) ? null : echoAfterKeep(hand, die);

  int get foeGuard => hand.enemy?['block'] as int? ?? 0;

  void _addKeep(int die) {
    final echo = keepValue(die);
    if (echo == null) return;
    hand.apply({'type': 'keep', 'die': die});
    moves.add((die: die, action: 'keep', value: echo, bonus: 0));
    _forecast();
  }

  void add(int die, String action) {
    if (action == 'keep') return _addKeep(die);
    final amount = value(die, action);
    if (amount == null) return;
    final events = hand.apply({'type': 'assign', 'die': die, 'action': action});
    if (!events.any((e) => e['type'] == 'die_assigned')) return;
    if (die == charged && action == 'block') vent(hand, chargeBonus);
    final bonus = events
        .where((e) => e['type'] == 'keystone_triggered')
        .fold<int>(0, (n, e) => n + (e['amount'] as int));
    moves.add((die: die, action: action, value: amount, bonus: bonus));
    kills = events.any((e) => e['type'] == 'encounter_won');
    finished = kills || events.any((e) => e['type'] == 'encounter_lost');
    _forecast();
  }

  void _forecast() {
    foeHp = kills ? 0 : hand.enemy?['hp'] as int? ?? 0;
    carried = 0;
    afterHp = life;
    endFoeHp = foeHp;
    if (finished) return;
    final end = Sim.restore(hand.snapshot());
    final events = end.apply({'type': 'end_turn'});
    for (final e in events) {
      if (e['type'] == 'keystone_triggered' &&
          e['keystone'] == 'living_bastion') {
        carried = e['amount'] as int;
      }
    }
    afterHp = end.player['hp'] as int;
    endFoeHp = events.any((e) => e['type'] == 'encounter_won')
        ? 0
        : end.enemy?['hp'] as int? ?? foeHp;
  }

  void undo() {
    if (moves.isEmpty) return;
    final keep = moves.take(moves.length - 1).toList();
    moves.clear();
    finished = false;
    kills = false;
    hand = Sim.restore(initial);
    _forecast();
    for (final move in keep) {
      add(move.die, move.action);
    }
  }
}
