import 'package:emberdelve/game/hunt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('The run keeps its oath across midnight and resume', () {
    final day = huntDay(DateTime(2026, 12, 31));
    expect(huntDay(DateTime(2027)), day + 1);
    expect(featured(day), isNot(featured(day + 1)));
    expect(Hunt.restore(null), isNull);
    final hunt = Hunt(0)
      ..observe([
        {'type': 'encounter_started'},
        {'type': 'exact_kill'},
      ], false);
    final restored = Hunt.restore(hunt.save())!;
    expect(restored.sealed, isTrue);
    expect(restored.marks, 1);
    restored.observe([
      {'type': 'exact_kill'},
    ], true);
    expect(restored.score, 6);
    final stats = <String, int>{};
    restored.bank(stats);
    expect(restored.earned, isTrue);
    Hunt(0)
      ..marks = 2
      ..bank(stats);
    expect(stats['hunt_days'], 1);
    expect(stats['hunt_record'], 6);
    Hunt(5)
      ..marks = 4
      ..bank(stats);
    expect(stats['hunt_days'], 2);
    expect(stats['hunt_record'], 8);
  });
  test('Only full blocks count and off-day mastery still gilds', () {
    final hunt = Hunt(0)..relic = Oath.shield;
    hunt.observe([
      for (final damage in [1, 0, 0, 0])
        {'type': 'enemy_attacked', 'damage': damage, 'blocked': 2},
      {'type': 'enemy_attacked', 'damage': 0, 'blocked': 0},
    ], false);
    final stats = <String, int>{};
    hunt.bank(stats);
    expect(hunt.score, 3);
    expect(Oath.shield.mastered(stats), isTrue);
    expect(stats['hunt_days'], isNull);
  });
  test('Count ignitions, never lingering burn', () {
    final hunt = Hunt(2)
      ..observe([
        {'type': 'burn_applied', 'target': 'slag_snail'},
        {'type': 'burn_tick'},
      ], true);
    expect(hunt.marks, 2);
  });
  test('Combat counters exclude absorbed damage, overkill and relic block', () {
    final stats = <String, int>{};
    recordFights(stats, [
      {'type': 'damage_dealt', 'amount': 10, 'blocked': 3, 'enemy_hp': 2},
      {'type': 'burn_tick', 'amount': 4, 'enemy_hp': -2},
      {'type': 'block_gained', 'amount': 4, 'source': 'relic'},
      {'type': 'block_gained', 'amount': 3},
      {'type': 'combo_pair'},
      {'type': 'combo_triple'},
      {'type': 'combo_straight'},
      {'type': 'encounter_won'},
    ]);
    expect(stats, {
      'damage_dealt': 9,
      'biggest_hit': 7,
      'block_gained': 3,
      'combos_rolled': 3,
      'fights_won': 1,
    });
  });
  test('Like-sized rewards respect bonuses', () {
    expect(rewardIndex(['d6', 'd6_ember']), 1);
    expect(rewardIndex(['d6_keen', 'd6_forged']), 1);
    expect(rewardIndex(['d8', 'd6_forged']), 0);
  });
}
