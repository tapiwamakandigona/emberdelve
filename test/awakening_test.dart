import 'dart:convert';
import 'package:emberdelve/game/awakening.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/hunt.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/sim.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Fixed runs and old saves cannot enable powers', () {
    final c = GameController()..startRun(seed: 41, boons: true);
    c.selectOath(Oath.fang);
    expect(c.hunt!.awake, isFalse);
    expect(Hunt.restore({'day': 2, 'id': 'shield'})!.awake, isFalse);
  });
  test('All eight bosses have distinct, restorable phase cycles', () {
    final names = <String>{};
    final cycles = <String>{};
    for (final id in [
      'ember_tyrant',
      'ashen_colossus',
      'pyre_matriarch',
      'cinder_hierophant',
      'the_bellows',
      'ashfall_twins',
      'slag_regent',
      'hearthless_king',
    ]) {
      final s = Sim(42);
      s.enemy = {
        'id': id,
        'hp': 50,
        'max_hp': 100,
        'boss': true,
        'block': 14,
        'pattern': [
          {'kind': 'attack', 'amount': 30},
        ],
      };
      final notice = awakenTurn(s, Oath.fang, [
        {'type': 'turn_started'},
      ]);
      expect(notice, contains('Phase II'));
      expect(s.enemy!['block'], 4);
      final restored = Sim.restore(jsonDecode(jsonEncode(s.snapshot())));
      final foe = restored.enemy!;
      names.add(foe['act']);
      cycles.add(jsonEncode(foe['pattern']));
      expect(foe['intent'], foe['pattern'][0]);
      expect(
        awakenTurn(restored, Oath.fang, [
          {'type': 'turn_started'},
        ]),
        isNot(contains('Phase II')),
      );
    }
    expect(names, hasLength(8));
    expect(cycles, hasLength(8));
  });
  test('Mirror Shell requires a complete block and Moth grants one reroll', () {
    final s = Sim(1)..enemy = {'hp': 8, 'max_hp': 10};
    s.player['block'] = 2;
    for (final damage in [1, 0]) {
      awakenTurn(s, Oath.shield, [
        {'type': 'turn_started'},
        {'type': 'enemy_attacked', 'blocked': 8, 'damage': damage},
      ]);
    }
    expect(s.player['block'], 6);
    final tick = <Map<String, Object?>>[
      {'type': 'burn_tick'},
      {'type': 'turn_started'},
    ];
    awakenTurn(s, Oath.moth, tick);
    expect(s.player['free_reroll'], true);
    expect(s.player['block'], 6);
    expect(awakenTurn(s, Oath.moth, tick), contains('+4 block'));
    expect(s.player['block'], 10);
    expect(s.player['free_reroll'], true);
  });
  test('Rubble depends on actual guard and pool size, before Fang', () {
    expect(rubbleCover(4, 26), 12);
    expect(rubbleCover(6, 26), 8);
    expect(rubbleCover(7, 26), 4);
    expect(rubbleCover(8, 26), 0);
    expect(rubbleCover(11, 26), 0);
    expect(rubbleCover(6, 5), 2);
    expect(rubbleCover(6, 0), 0);
    final s = Sim(1)
      ..enemy = {'id': 'ashen_colossus', 'hp': 85, 'max_hp': 112, 'block': 10};
    s.player['dice'] = List.filled(6, 'd6');
    s.player['block'] = 2;
    awakenTurn(s, Oath.fang, [
      {'type': 'turn_started'},
    ]);
    expect(s.player['block'], 7);
    expect(s.enemy!['block'], 5);
    s.enemy!['id'] = 'slag_regent';
    awakenTurn(s, Oath.fang, [
      {'type': 'turn_started'},
    ]);
    expect(s.player['block'], 7);
    expect(s.enemy!['block'], 0);
  });
  test(
    'Warden campaign resolves the advertised intent before Kingsfall',
    () async {
      final c = GameController()..debugNextRunSeed = 41;
      c.startRun(boons: true, character: 'warden');
      c.selectOath(Oath.shield);
      expect(Hunt.restore(c.hunt!.save())!.awake, isTrue);
      bool crossed = false;
      for (int i = 0; i < 900; i++) {
        final s = c.sim!;
        final cmd = botCmd(s);
        if (cmd == null) break;
        final old = s.enemy?['intent'];
        final before = s.enemy?['act'];
        final events = c.apply(cmd);
        if (s.enemy?['act'] != null && before == null) {
          crossed = true;
          expect(s.enemy!['act'], 'Kingsfall');
          expect(s.enemy!['intent']['kind'], 'charge');
          expect(
            events.firstWhere((e) => e['type'] == 'intent_shown')['kind'],
            'charge',
          );
          expect(old['kind'], 'block');
          expect(s.enemy!['block'], old['amount']);
          c.sim = Sim.restore(jsonDecode(jsonEncode(s.snapshot())));
        }
      }
      expect(crossed, true);
      expect(c.sim!.phase, 'run_won');
      await c.flushSaves();
    },
  );
}
