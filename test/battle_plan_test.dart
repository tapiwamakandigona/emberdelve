import 'package:emberdelve/game/reroll_chances.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:emberdelve/game/battle_plan.dart';
import 'package:emberdelve/sim/sim.dart';

Sim? fight(int seed) {
  final sim = Sim(seed);
  sim.apply({'type': 'start_run', 'character': 'kindler'});
  final map = sim.state()['map'] as Map;
  final next = (map['edges']['${map['position']}'] as List).first;
  sim.apply({'type': 'choose_node', 'node': next});
  if (sim.phase != 'player_turn') return null;
  sim.apply({'type': 'roll'});
  return sim;
}

void main() {
  test('Twin Bellows rewards alternating moves and rewinds with Undo', () {
    final sim = Iterable.generate(
      100,
      (i) => fight(i + 1),
    ).whereType<Sim>().first;
    sim.run!['keystones'] = ['twin_bellows'];
    sim.enemy!['hp'] = 100;
    final plan = BattlePlan(sim);
    plan.add(1, 'attack');
    plan.add(2, 'block');
    plan.add(3, 'attack');
    expect(plan.keystoneBonus, 3);
    plan.undo();
    expect(plan.keystoneBonus, 1);
    plan.add(3, 'block');
    expect(plan.keystoneBonus, 1);
  });

  test(
    'reroll chances count repeated outcomes, retained combos, free rerolls and Flint Week',
    () {
      final sim = Iterable.generate(
        100,
        (i) => fight(i + 1),
      ).whereType<Sim>().first;
      sim.player['dice'] = ['d6', 'd6', 'd6', 'd6', 'd6'];
      sim.player['rolled'] = [3, 5, 5, 6, 5];
      final before = sim.stateHash();
      expect(rerollChances(sim, {1}), (
        outcomes: 6,
        pairs: 0,
        triples: 6,
        straights: 1,
      ));
      expect(rerollChances(sim, {1, 2}), (
        outcomes: 36,
        pairs: 25,
        triples: 11,
        straights: 11,
      ));
      expect(sim.stateHash(), before);
      sim.player['free_reroll'] = true;
      sim.player['rolled'] = [6, 5, 5, 6, 5];
      expect(rerollChances(sim, {1})!.pairs, 1);
      sim.mutators = {'all_d4'};
      expect(rerollChances(sim, {1, 2})!.outcomes, 16);
      expect(rerollChances(sim, {1, 2, 3}), isNull);
    },
  );

  test(
    'ordered predictions agree with independent play and never consume the active roll',
    () {
      int checked = 0;
      for (int seed = 1; seed <= 100; seed++) {
        final source = fight(seed);
        if (source == null) continue;
        final saved = source.snapshot();
        final plan = BattlePlan(source);
        final baseline = plan.afterHp;
        plan.add(1, 'attack');
        plan.add(1, 'block');
        expect(plan.moves.length, 1);
        plan.undo();
        expect(plan.afterHp, baseline);
        expect(plan.hand.stateHash(), source.stateHash());
        final live = Sim.restore(saved);
        for (int i = plan.dice.length; i >= 1 && !plan.finished; i--) {
          final verb = (seed + i) % 3 == 0 ? 'block' : 'attack';
          plan.add(i, verb);
          live.apply({'type': 'assign', 'die': i, 'action': verb});
          expect(plan.hand.stateHash(), live.stateHash());
        }
        expect(source.snapshot(), saved);
        if (!plan.finished) {
          final events = live.apply({'type': 'end_turn'});
          expect(plan.afterHp, live.player['hp']);
          expect(
            plan.endFoeHp,
            events.any((e) => e['type'] == 'encounter_won')
                ? 0
                : live.enemy!['hp'],
          );
        }
        checked++;
      }
      expect(checked, greaterThan(25));
    },
  );
  test(
    'a lethal plan stops, undo restores, and a spent die cannot be reused',
    () {
      final sim = Iterable.generate(
        100,
        (i) => fight(i + 1),
      ).whereType<Sim>().first;
      sim.enemy!['hp'] = 1;
      sim.enemy!['block'] = 0;
      sim.apply({'type': 'assign', 'die': 1, 'action': 'block'});
      final plan = BattlePlan(sim);
      expect(plan.value(1, 'attack'), isNull);
      plan.add(2, 'attack');
      expect(plan.kills, isTrue);
      expect(plan.foeHp, 0);
      expect(plan.value(3, 'attack'), isNull);
      plan.undo();
      expect(plan.foeHp, 1);
      expect(plan.shield, sim.player['block']);
      expect(plan.value(2, 'attack'), isNotNull);
    },
  );
}
