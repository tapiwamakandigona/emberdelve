import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:emberdelve/data/characters.dart';
import 'package:emberdelve/game/battle_plan.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/hunt.dart';
import 'package:emberdelve/game/wildfire.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/sim.dart';

void main() {
  test('All delvers have distinct, achievable powers', () {
    final names = <String>{};
    for (final char in charactersOrder) {
      final rolls = [
        [1, 1, 2, 3, 4, 5, 6, 6, 7, 8],
        [1, 2, 3, 4, 5],
        [1, 1, 1, 2, 2, 3],
        [2, 3, 4, 5, 6, 7, 8],
      ];
      final results = rolls
          .map(
            (hand) => signature(
              char,
              hand,
              hp: 12,
              maxHp: 30,
              block: 3,
              rerolled: true,
              maxima: 2,
              burn: 3,
              gold: 30,
            ),
          )
          .toList();
      expect(names.add(results.first.name), true, reason: char);
      expect(results.any((a) => a.power > 0), true, reason: char);
      expect(results.every((a) => a.power <= 12), true);
    }
  });
  test('Warden can bank, save, reroll, and spend only once', () async {
    final c = GameController()..debugNextRunSeed = 48;
    c.startRun(character: 'warden', boons: true);
    c.selectOath(Oath.moth, wild: true);
    c.apply({'type': 'choose_boon', 'index': 2});
    c.apply({'type': 'choose_node', 'node': 5});
    c.apply({'type': 'roll'});
    expect(c.hunt!.charged, 1);
    expect(c.hunt!.bonus, 5);
    final plan = BattlePlan(c.sim!);
    expect(plan.value(1, 'attack'), 6);
    plan.add(1, 'attack');
    plan.undo();
    expect(c.hunt!.best, 0);
    c.apply({'type': 'assign', 'die': 2, 'action': 'attack'});
    c.apply({'type': 'assign', 'die': 4, 'action': 'attack'});
    c.apply({'type': 'end_turn'});
    expect(c.hunt!.bankLevel, 1);
    c.apply({'type': 'roll'});
    c.sim = Sim.restore(jsonDecode(jsonEncode(c.sim!.snapshot())));
    c.hunt = Hunt.restore(c.hunt!.save());
    expect(c.hunt!.bonus, 10);
    c.apply({
      'type': 'reroll_risky',
      'dice': [1, 3],
    });
    expect(c.hunt!.charged, 3);
    c.apply({'type': 'assign', 'die': 3, 'action': 'attack'});
    expect(c.hunt!.spent, false);
    final forecast = BattlePlan(c.sim!, charged: 3, chargeBonus: c.hunt!.bonus);
    final predicted = forecast.value(3, 'block');
    forecast.add(3, 'block');
    expect(forecast.hand.enemy!['burn'], 3);
    expect(c.sim!.enemy!['burn'], 0);
    forecast.undo();
    expect(forecast.hand.enemy!['burn'], 0);
    forecast.add(3, 'block');
    final e = c.apply({'type': 'assign', 'die': 3, 'action': 'block'});
    expect(
      e.firstWhere((e) => e['type'] == 'die_assigned')['value'],
      predicted,
    );
    expect(c.sim!.enemy!['burn'], forecast.hand.enemy!['burn']);
    expect(c.hunt!.best, 10);
    expect(c.hunt!.bankLevel, 0);
    expect(c.hunt!.spent, true);
    await c.flushSaves();
  });
  test('Shared runs cannot activate and empty turns never build bank', () {
    final c = GameController()..startRun(seed: 48, boons: true);
    c.selectOath(Oath.shield, wild: true);
    expect(c.hunt!.wild, false);
    final h = Hunt(0)
      ..wild = true
      ..awake = true
      ..charged = 1;
    wildfire(Sim(2), h, [
      {'type': 'turn_started'},
    ]);
    expect(h.bankLevel, 0);
  });
  test(
    'Full roster completes all three wildfire oaths without stalled turns',
    () async {
      for (final char in charactersOrder) {
        for (final oath in Oath.values) {
          final c = GameController()
            ..debugNextRunSeed = 41 + charactersOrder.indexOf(char) % 8;
          c.startRun(character: char, boons: true);
          c.selectOath(oath, wild: true);
          expect(c.sim!.run!['character'], char);
          for (int i = 0; i < 1000; i++) {
            final cmd = botCmd(c.sim!);
            if (cmd == null) break;
            c.apply(cmd);
          }
          expect(c.phase, anyOf('run_lost', 'run_won'), reason: '$char $oath');
          expect(c.hunt!.best, inInclusiveRange(0, 96));
          await c.flushSaves();
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
