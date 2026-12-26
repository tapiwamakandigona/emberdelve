// The Eternal Descent: the Keep rule, every new die, relic and foe trait, act
// changes, sparing, contracts, memories, banking and saves. Values are worked
// out by hand from the rules in lib/data/deep.dart, not read back from code.
import 'dart:convert';
import 'dart:io';

import 'package:emberdelve/audio/audio_service.dart';
import 'package:emberdelve/data/characters.dart';
import 'package:emberdelve/data/deep.dart';
import 'package:emberdelve/data/dice.dart';
import 'package:emberdelve/data/enemies.dart';
import 'package:emberdelve/data/events.dart';
import 'package:emberdelve/data/relics.dart';
import 'package:emberdelve/data/tracks.dart';
import 'package:emberdelve/game/battle_plan.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/meta/cloud_merge.dart';
import 'package:emberdelve/meta/meta.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/combat.dart';
import 'package:emberdelve/sim/run_layer.dart';
import 'package:emberdelve/sim/sim.dart';
import 'package:emberdelve/sim/tactician.dart';
import 'package:emberdelve/ui/art.dart';
import 'package:flutter_test/flutter_test.dart';

typedef Ev = List<Map<String, Object?>>;

/// A fight below against [foe] with a known hand already on the table.
Sim fight(
  String foe,
  List<int> rolled, {
  List<String>? dice,
  List<String> relics = const [],
  int seed = 7,
}) {
  final s = Sim(seed)
    ..apply({
      'type': 'start_run',
      'mutators': ['eternal'],
    });
  s.player['dice'] = dice ?? List.filled(rolled.length, 'd6');
  (s.run!['relics'] as List).addAll(relics);
  final ev = <Map<String, Object?>>[];
  combatBegin(s, foe, enemyDef(foe).elite, ev);
  s.apply({'type': 'roll'});
  set(s, rolled);
  return s;
}

/// Put exact faces on the table. No combo unless the faces make one.
void set(Sim s, List<int> rolled) {
  s.player['rolled'] = rolled.toList();
  s.player['rolled_max'] = List.filled(rolled.length, false);
  s.player['rolled_face'] = rolled.toList();
  s.player['combo_bonus'] = List.filled(rolled.length, 0);
  s.enemy!['burn'] = 0;
}

Ev act(Sim s, int die, String verb) => verb == 'keep'
    ? s.apply({'type': 'keep', 'die': die})
    : s.apply({'type': 'assign', 'die': die, 'action': verb});
Ev end(Sim s) => s.apply({'type': 'end_turn'});
Map? of(Ev ev, String type) =>
    ev.where((e) => e['type'] == type).firstOrNull;
int hit(Sim s, int die) => of(act(s, die, 'attack'), 'damage_dealt')!['amount'] as int;
int foeHp(Sim s) => s.enemy!['hp'] as int;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    MetaStore.dirOverride = Directory.systemTemp.createTempSync().path;
  });

  group('keep', () {
    test('a kept die holds its face and adds 3, then 6, then rings', () {
      final s = fight('silt_walker', [5, 2, 4]);
      s.player['hp'] = s.player['max_hp'] = 500;
      expect(of(act(s, 1, 'keep'), 'die_kept')!['echo'], 3);
      end(s);
      s.apply({'type': 'roll'});
      expect((s.player['rolled'] as List)[0], 5);
      expect((s.player['echo'] as Map)['1'], 3);
      expect(echoRings(s, 1), isFalse);
      act(s, 1, 'keep');
      end(s);
      s.apply({'type': 'roll'});
      expect((s.player['echo'] as Map)['1'], 6);
      expect(echoRings(s, 1), isTrue);
      s.player['combo_bonus'] = [0, 0, 0];
      expect(hit(s, 1), 11);
    });

    test('taking it back is free and leaves no trace', () {
      final s = fight('tithe_eel', [5, 2, 4]);
      final before = s.stateHash();
      act(s, 1, 'keep');
      expect(s.stateHash(), isNot(before));
      act(s, 1, 'keep');
      expect(s.stateHash(), before);
    });

    test('two at most, never a spent die, never above the kiln', () {
      final s = fight('silt_walker', [5, 2, 4]);
      act(s, 1, 'keep');
      act(s, 2, 'keep');
      expect(of(act(s, 3, 'keep'), 'invalid_command')!['reason'], 'keep_full');
      act(s, 3, 'attack');
      act(s, 1, 'keep');
      expect(
        of(act(s, 3, 'keep'), 'invalid_command')!['reason'],
        'die_already_assigned',
      );
      expect(
        of(act(s, 2, 'attack'), 'invalid_command')!['reason'],
        'die_is_kept',
      );
      final up = Sim(3)..apply({'type': 'start_run'});
      combatBegin(up, 'ash_rat', false, []);
      up.apply({'type': 'roll'});
      expect(
        of(act(up, 1, 'keep'), 'invalid_command')!['reason'],
        'keep_unavailable',
      );
      expect(up.player.containsKey('echo'), isFalse);
      expect(up.player.containsKey('kept'), isFalse);
    });

    test('a kept die draws nothing from the dice stream', () {
      final a = fight('silt_walker', [5, 2, 4]);
      final b = Sim.restore(a.snapshot());
      a.player['hp'] = b.player['hp'] = 400;
      act(a, 1, 'keep');
      end(a);
      end(b);
      a.apply({'type': 'roll'});
      b.apply({'type': 'roll'});
      // One draw fewer: a's 2nd and 3rd dice took b's 1st and 2nd rolls.
      expect(
        (a.player['rolled'] as List).sublist(1),
        (b.player['rolled'] as List).sublist(0, 2),
      );
    });

    test('rerolling a carried die gives up its Echo', () {
      final s = fight('silt_walker', [5, 2, 4]);
      s.player['hp'] = 400;
      act(s, 1, 'keep');
      end(s);
      s.apply({'type': 'roll'});
      s.apply({
        'type': 'reroll_risky',
        'dice': [1],
      });
      expect((s.player['echo'] as Map).containsKey('1'), isFalse);
    });

    test('nothing carries from one fight into the next', () {
      final s = fight('silt_walker', [5, 2, 4]);
      act(s, 1, 'keep');
      combatBegin(s, 'bell_mites', false, []);
      expect(s.player['kept'], isEmpty);
      expect(s.player['echo'], isEmpty);
    });

    test('the Sounder keeps one above and three below', () {
      final s = Sim(4)..apply({'type': 'start_run', 'character': 'sounder'});
      expect(keepCap(s), 1);
      final d = Sim(4)
        ..apply({
          'type': 'start_run',
          'character': 'sounder',
          'mutators': ['eternal'],
        });
      expect(keepCap(d), 3);
    });
  });

  group('dice', () {
    test('Tidal +5 a turn, Nadir +6 a turn', () {
      final s = fight('silt_walker', [4, 4], dice: ['d6_tide', 'd12_nadir']);
      expect(echoAfterKeep(s, 1), 5);
      expect(echoAfterKeep(s, 2), 6);
    });
    test('Twinned Coal pays 4 only beside its double', () {
      expect(hit(fight('silt_walker', [3, 3], dice: ['d8_twin', 'd6']), 1), 7);
      expect(hit(fight('silt_walker', [3, 4], dice: ['d8_twin', 'd6']), 1), 3);
    });
    test('Looking-Glass copies a higher face just spent, never a lower', () {
      final s = fight('silt_walker', [2, 6], dice: ['d8_mirror', 'd6']);
      act(s, 2, 'block');
      expect(hit(s, 1), 6);
      final t = fight('silt_walker', [5, 1], dice: ['d8_mirror', 'd6']);
      act(t, 2, 'block');
      expect(hit(t, 1), 5);
    });
    test('Rime lowers the shown hit, and the shown hit is what lands', () {
      final s = fight('silt_walker', [4], dice: ['d8_rime']);
      final shown = (s.enemy!['intent'] as Map)['amount'] as int;
      final ev = act(s, 1, 'attack');
      expect(of(ev, 'chilled')!['amount'], 3);
      expect((s.enemy!['intent'] as Map)['amount'], shown - 3);
      final hp = s.player['hp'] = 400;
      end(s);
      expect(s.player['hp'], hp - (shown - 3));
    });
    test('Rime on a burning foe bursts for twice the burn and clears it', () {
      final s = fight('silt_walker', [4], dice: ['d8_rime']);
      s.enemy!['burn'] = 5;
      final hp = foeHp(s);
      final shown = (s.enemy!['intent'] as Map)['amount'];
      final ev = act(s, 1, 'attack');
      expect(of(ev, 'steam_burst')!['amount'], 10);
      expect(foeHp(s), hp - 4 - 10);
      expect(s.enemy!['burn'], 0);
      expect((s.enemy!['intent'] as Map)['amount'], shown);
    });
    test('a steam burst can finish a fight', () {
      final s = fight('silt_walker', [4], dice: ['d8_rime']);
      s.enemy!['burn'] = 5;
      s.enemy!['hp'] = 12;
      expect(of(act(s, 1, 'attack'), 'encounter_won'), isNotNull);
      expect(s.phase, isNot('player_turn'));
    });
    test('Hollow Core costs 2 HP and can never kill its owner', () {
      final s = fight('silt_walker', [4, 4], dice: ['d10_hollow', 'd10_hollow']);
      s.player['hp'] = 3;
      expect(hit(s, 1), 10);
      expect(s.player['hp'], 1);
      act(s, 2, 'block');
      expect(s.player['hp'], 1);
    });
    test('a seed grows once per won fight and keeps its tempered mark', () {
      final s = fight('silt_walker', [4, 6], dice: ['d4_seed', 'd6']);
      s.run!['custom_dice'] = {
        'custom_9': {'base': 'd4_seed', 'face': 2, 'rune': 'blade'},
      };
      s.player['dice'] = ['d4_seed', 'custom_9'];
      s.enemy!['hp'] = 1;
      act(s, 1, 'attack');
      expect((s.player['dice'] as List)[0], 'd6_seed');
      expect((s.run!['custom_dice'] as Map)['custom_9'], {
        'base': 'd6_seed',
        'face': 2,
        'rune': 'blade',
      });
      var id = 'd4_seed';
      final chain = [id];
      while (dieDef(id).mods['grows_to'] != null) {
        chain.add(id = dieDef(id).mods['grows_to'] as String);
      }
      expect(chain.map((d) => dieDef(d).size), [4, 6, 8, 10, 12]);
    });
  });

  group('relics', () {
    test('Sounding Line, Salt Bell and Moth in Amber', () {
      final s = fight(
        'silt_walker',
        [4, 4],
        relics: ['sounding_line', 'salt_bell', 'moth_in_amber'],
      );
      expect(keepCap(s), 3);
      expect(echoAfterKeep(s, 1), 4);
      s.player['echo'] = {'1': 8};
      expect(echoAfterKeep(s, 1), 12);
      s.player['echo'] = {'1': 12};
      expect(echoRings(s, 1), isTrue);
    });
    test('Patient Stone guards per kept die and cannot be farmed', () {
      final s = fight('silt_walker', [4, 4], relics: ['patient_stone']);
      act(s, 1, 'keep');
      expect(s.player['block'], 4);
      act(s, 1, 'keep');
      expect(s.player['block'], 0);
      act(s, 1, 'keep');
      s.player['block'] = 1; // a riposte ate it
      expect(
        of(act(s, 1, 'keep'), 'invalid_command')!['reason'],
        'keep_block_spent',
      );
    });
    test('Black Pearl heals 5 on an exact kill, up to full', () {
      final s = fight('silt_walker', [4], relics: ['black_pearl']);
      s.player['hp'] = 10;
      s.enemy!['hp'] = 4;
      act(s, 1, 'attack');
      expect(s.player['hp'], 15);
    });
    test('Unlit Crown: +3 attack, 3 HP down at the door, never dead', () {
      final s = fight('silt_walker', [4], relics: ['unlit_crown']);
      expect(s.player['hp'], (s.player['max_hp'] as int) - 3);
      expect(hit(s, 1), 7);
      s.player['hp'] = 2;
      combatBegin(s, 'bell_mites', false, []);
      expect(s.player['hp'], 1);
    });
    test('Brine Censer and Glass Abacus fire from real rolls, once', () {
      for (var seed = 1; seed < 60; seed++) {
        final s = fight('silt_walker', [1], relics: [
          'brine_censer',
          'glass_abacus',
        ]);
        s.player['dice'] = List.filled(9, 'd4');
        final ev = <Map<String, Object?>>[];
        combatBegin(s, 'silt_walker', false, ev);
        final roll = s.apply({'type': 'roll'});
        final burn = of(roll, 'burn_applied');
        if (burn != null) expect(burn['stacks'], 6);
        if (of(roll, 'combo_straight') != null) {
          expect(s.player['block'], 7);
          return;
        }
      }
      fail('no straight in 60 hands');
    });
  });

  group('foes', () {
    test('Shell halves strikes under 9 and leaves 9 whole', () {
      final s = fight('drowned_sentinel', [8, 9], dice: ['d10', 'd10']);
      expect(hit(s, 1), 4);
      expect(hit(s, 2), 9);
    });
    test('Swarm caps a strike at 8 but not your block', () {
      final s = fight('bell_mites', [10, 10], dice: ['d10', 'd10']);
      expect(hit(s, 1), 8);
      expect(of(act(s, 2, 'block'), 'block_gained')!['amount'], 10);
    });
    test('Hungry adds 4 to the badge per kept die and takes it off again', () {
      final s = fight('tithe_eel', [4, 4]);
      int shown() => (s.enemy!['intent'] as Map)['amount'] as int;
      final base = shown();
      act(s, 1, 'keep');
      act(s, 2, 'keep');
      expect(shown(), base + 8);
      act(s, 2, 'keep');
      expect(shown(), base + 4);
    });
    test('Mirror raises your best strike as guard, up to its cap', () {
      final s = fight('glass_cantor', [6, 3]);
      s.player['hp'] = 400;
      act(s, 1, 'attack');
      act(s, 2, 'attack');
      expect(of(end(s), 'mirror_guard')!['amount'], 6);
      expect(s.enemy!['block'], 6);
      final t = fight('glass_cantor', [12, 12], dice: ['d12', 'd12']);
      t.player['hp'] = 400;
      t.player['combo_bonus'] = [30, 0];
      act(t, 1, 'attack');
      expect(of(end(t), 'mirror_guard')!['amount'], 16);
    });
    test('Debt takes 5 from the first die spent, and keeping is not spending',
        () {
      final s = fight('the_unpaid', [6, 6, 4]);
      act(s, 3, 'keep');
      expect(hit(s, 1), 1);
      expect(hit(s, 2), 6);
    });
    test('the Weighmaster lets you pass after three even turns', () {
      final s = fight('weighmaster', [5, 4]);
      s.player['hp'] = s.player['max_hp'] = 500;
      for (var i = 1; i <= 3; i++) {
        act(s, 1, 'attack');
        act(s, 2, 'block');
        final ev = end(s);
        expect(of(ev, 'scales_even')!['even'], i);
        if (i < 3) {
          expect(of(ev, 'foe_spared'), isNull);
          s.apply({'type': 'roll'});
          set(s, [5, 4]);
        } else {
          expect(of(ev, 'foe_spared'), isNotNull);
          expect(of(ev, 'encounter_won'), isNotNull);
          expect(s.run!['spared'], 1);
        }
      }
    });
    test('an uneven turn does not count and does not reset', () {
      final s = fight('weighmaster', [6, 1]);
      s.player['hp'] = 500;
      act(s, 1, 'attack');
      act(s, 2, 'block');
      expect(of(end(s), 'scales_even'), isNull);
      expect(s.enemy!['even'], isNull);
    });
    test('boss acts open by HP at a turn boundary, skipping what was burst',
        () {
      final s = fight('ysmere', [1]);
      s.player['hp'] = 900;
      final full = s.enemy!['max_hp'] as int;
      expect(s.enemy!['act'], 'The Count');
      s.enemy!['hp'] = full * 66 ~/ 100;
      final ev = end(s);
      expect(of(ev, 'act_opened')!['act'], 'High Water');
      expect(s.enemy!['trait'], 'hungry');
      expect((s.enemy!['intent'] as Map)['kind'], 'attack');
      end(s);
      expect((s.enemy!['intent'] as Map)['kind'], 'counter');

      final t = fight('ysmere', [1]);
      t.player['hp'] = 900;
      t.enemy!['hp'] = 10;
      expect(of(end(t), 'act_opened')!['act'], 'Last Light');
      expect(t.enemy!['trait'], 'shell');
    });
    test('the last act of the Ember drops its trait', () {
      final s = fight('first_ember', [1]);
      s.player['hp'] = 900;
      s.enemy!['hp'] = 10;
      end(s);
      expect(s.enemy!['act'], 'Eternal');
      expect(s.enemy!.containsKey('trait'), isFalse);
    });
  });

  group('rooms', () {
    Sim room(String id) {
      final s = Sim(5)
        ..apply({
          'type': 'start_run',
          'mutators': ['eternal'],
        });
      s.phase = 'event';
      s.event = id;
      return s;
    }

    test('a contract raises exactly the foes it names', () {
      final s = room('the_broker');
      s.apply({'type': 'event_choose', 'option': 1});
      expect((s.player['dice'] as List).last, 'd12_nadir');
      int opening() {
        combatBegin(s, 'silt_walker', false, []);
        return (s.enemy!['intent'] as Map)['amount'] as int;
      }

      final first = opening(), second = opening(), third = opening();
      expect(first, third + 4);
      expect(second, third + 4);
      expect(s.run!.containsKey('debt'), isFalse);
    });
    test('memories are found once each', () {
      final s = room('drowned_library');
      final ev = s.apply({'type': 'event_choose', 'option': 1});
      expect(of(ev, 'memory_found')!['memory'], 1);
      expect(s.run!['memories'], [1]);
    });
    test('the Listening Door opens only for a die that rang', () {
      final s = fight('silt_walker', [5, 6]);
      s.player['echo'] = {'1': 6};
      s.enemy!['hp'] = 6;
      act(s, 2, 'attack');
      expect(s.run!['heard'], isTrue);
      final quiet = fight('silt_walker', [5, 6]);
      quiet.player['echo'] = {'1': 3};
      quiet.enemy!['hp'] = 6;
      act(quiet, 2, 'attack');
      expect(quiet.run!['heard'], isNull);
    });
  });

  group('data', () {
    test('every id resolves, and nothing leaks into the seeded pools', () {
      expect(deepDiceOrder.every(deepDice.containsKey), isTrue);
      expect(deepRelicsOrder.toSet(), deepRelics.keys.toSet());
      expect(deepEnemiesOrder.toSet(), deepEnemies.keys.toSet());
      expect(deepEnemiesOrder.toSet(), deepFoes.keys.toSet());
      expect(deepEventsOrder.toSet(), deepEvents.keys.toSet());
      for (final id in deepDice.keys) {
        expect(diceOrder.contains(id) || dice.containsKey(id), isFalse);
      }
      expect(relicsOrder.toSet().intersection(deepRelics.keys.toSet()), isEmpty);
      expect(
        enemiesOrder.toSet().intersection(deepEnemies.keys.toSet()),
        isEmpty,
      );
      expect(eventsOrder.toSet().intersection(deepEvents.keys.toSet()), isEmpty);
      for (final d in deepDice.values) {
        final next = d.mods['grows_to'];
        if (next != null) expect(deepDice.containsKey(next), isTrue);
        for (final f in d.forgeTo) {
          expect(dieDef(f).id, f);
        }
      }
    });
    test('every painted scene, sheet, icon, song and sound is on disk', () {
      final files = [
        for (final s in Art.stages) Art.stage(s),
        for (final r in Art.rooms) Art.room(r),
        for (final r in [...deepRelicsOrder, 'memory']) Art.relicIcon(r),
        for (final e in deepEnemiesOrder) 'assets/images/enemies/$e.png',
        'assets/images/characters/sounder.png',
        Art.bgDeep,
        for (final t in gramophoneTracks)
          'assets/${AudioService.musicPaths[t.key]}',
        for (final s in AudioService.sfxPaths.values) 'assets/$s',
      ];
      for (final f in files) {
        expect(File(f).existsSync(), isTrue, reason: f);
      }
      final sheets =
          (jsonDecode(File('assets/images/sprite_meta.json').readAsStringSync())
                  as Map)['enemies']
              as List;
      expect(
        sheets.map((e) => (e as Map)['id']).toSet(),
        containsAll(deepEnemiesOrder),
      );
    });
  });

  group('runs', () {
    test('same seed, same descent, across a save in the middle', () {
      for (final seed in [11, 7919, 31676]) {
        Sim play({int? cut}) {
          var s = Sim(seed);
          var brain = Tactician(mutators: const ['eternal']);
          for (var i = 0; i < 3000; i++) {
            final cmd = brain.next(s);
            if (cmd == null) break;
            s.apply(cmd);
            if (i == cut) {
              s = Sim.restore(
                (jsonDecode(jsonEncode(s.snapshot())) as Map)
                    .cast<String, dynamic>(),
              );
            }
          }
          return s;
        }

        final a = play(), b = play(cut: 40);
        expect(a.phase, anyOf('run_won', 'run_lost'));
        expect(b.eventHash, a.eventHash);
        expect(b.stateHash(), a.stateHash());
      }
    });

    test('no invalid move and no dead end in 40 descents, two fathoms deep',
        () {
      for (var seed = 1; seed <= 40; seed++) {
        final s = Sim(seed * 97);
        var fathoms = 0;
        for (var i = 0; i < 4000; i++) {
          if (s.phase == 'run_won' && fathoms++ < 1) {
            s.apply({'type': 'descend'});
          }
          final cmd = botCmd(s, mutators: const ['eternal']);
          if (cmd == null) break;
          final ev = s.apply(cmd);
          expect(of(ev, 'invalid_command'), isNull, reason: '$seed $cmd $ev');
        }
        expect(s.phase, anyOf('run_won', 'run_lost'), reason: '$seed');
      }
    });

    test('descend is legal only from a won run and keeps the build', () {
      final s = Sim(9)..apply({'type': 'start_run'});
      expect(of(s.apply({'type': 'descend'}), 'invalid_command'), isNotNull);
      final w = Sim(1);
      while (true) {
        final cmd = botCmd(w, difficulty: 'easy', character: 'warden');
        if (cmd == null) break;
        w.apply(cmd);
      }
      expect(w.phase, 'run_won');
      final dice0 = List.of(w.player['dice'] as List);
      final relics0 = List.of(w.run!['relics'] as List);
      w.player['hp'] = 1;
      w.apply({'type': 'descend'});
      expect(w.phase, 'map');
      expect(w.player['dice'], dice0);
      expect(w.run!['relics'], relics0);
      expect(w.player['hp'], w.player['max_hp']);
      expect(w.map!['layers'], 7);
      expect(bossForRun(w), 'ysmere');
      expect(deepBoss(2), 'first_ember');
    });

    test('the plan shows what Keep, traits and acts will really do', () {
      var checked = 0;
      for (var seed = 1; seed <= 24; seed++) {
        final s = Sim(seed * 311);
        final brain = Tactician(mutators: const ['eternal']);
        for (var i = 0; i < 1500; i++) {
          if (s.phase == 'player_turn' &&
              s.player['rolled'] != null &&
              (s.player['assigned'] as Map).isEmpty) {
            final plan = BattlePlan(s);
            final moves = planTurn(s);
            for (final m in moves) {
              if (m['type'] == 'keep') plan.add(m['die'] as int, 'keep');
              if (m['type'] == 'assign') {
                plan.add(m['die'] as int, m['action'] as String);
              }
            }
            final live = Sim.restore(s.snapshot());
            for (final m in moves) {
              final ev = live.apply(m);
              final got = of(ev, 'die_assigned') ?? of(ev, 'die_kept');
              if (got != null) {
                final said = plan.moves.firstWhere((p) => p.die == m['die']);
                expect(got['value'] ?? got['echo'], said.value);
              }
            }
            if (!plan.kills && live.phase == 'player_turn') {
              expect(live.player['hp'], plan.afterHp);
              expect(live.enemy!['hp'], plan.endFoeHp);
            }
            checked++;
          }
          final cmd = brain.next(s);
          if (cmd == null) break;
          s.apply(cmd);
        }
      }
      expect(checked, greaterThan(200));
    });
  });

  group('player records', () {
    GameController fresh() => GameController(
      saveDirOverride: Directory.systemTemp.createTempSync().path,
    );
    void finish(GameController c, {String difficulty = 'easy'}) {
      for (var i = 0; i < 4000; i++) {
        final cmd = botCmd(c.sim!, difficulty: difficulty);
        if (cmd == null) return;
        c.apply(cmd);
      }
    }

    GameController wonCampaign() {
      for (var seed = 1; seed < 40; seed++) {
        final c = fresh()
          ..startRun(
            character: 'warden',
            boons: true,
            seed: seed,
            difficulty: 'easy',
          );
        finish(c);
        if (c.phase == 'run_won') return c;
      }
      throw StateError('no win');
    }

    test('the win above is paid once and a death below cannot take it', () {
      final c = wonCampaign();
      final embers = c.meta.embers, wins = c.meta.runsWon, runs = c.meta.runsPlayed;
      expect(c.canDescend, isTrue);
      c.descend();
      expect(c.phase, 'map');
      expect(c.sim!.run!['embers'], 0);
      expect(c.meta.embers, embers);
      c.sim!.player['hp'] = 1;
      finish(c);
      expect(c.meta.runsWon, wins);
      expect(c.meta.runsPlayed, runs);
      expect(c.meta.embers, embers + (c.sim!.run!['embers'] as int));
      expect(c.deepStat('deep_runs'), 1);
      // Repeated notifications or commands never bank twice.
      final after = c.meta.embers;
      c.apply({'type': 'end_turn'});
      expect(c.meta.embers, after);
    });

    test('shared, short and curated delves end where they always did', () {
      final c = fresh()..startDailyRun(clock: DateTime(2026, 5, 3));
      finish(c, difficulty: 'normal');
      expect(c.canDescend, isFalse);
      final s = fresh()..startRun(shortRoad: true, seed: 3, boons: true);
      finish(s);
      expect(s.canDescend, isFalse);
    });

    test('a descent survives being killed and resumed', () async {
      final dir = Directory.systemTemp.createTempSync().path;
      final c = GameController(saveDirOverride: dir)..meta.runsWon = 1;
      c.startEternal(character: 'kindler', seed: 7919);
      while (c.sim!.phase != 'player_turn') {
        c.apply(botCmd(c.sim!)!);
      }
      c.apply({'type': 'roll'});
      c.apply({'type': 'keep', 'die': 1});
      await c.flushSaves();
      final back = GameController(saveDirOverride: dir);
      await back.boot();
      expect(back.inDeep, isTrue);
      expect(back.sim!.stateHash(), c.sim!.stateHash());
      expect((back.sim!.player['assigned'] as Map)['1'], 'keep');
    });

    test('a truncated save falls back to the title, not a crash', () async {
      final dir = Directory.systemTemp.createTempSync().path;
      File('$dir/emberdelve_run.json').writeAsStringSync('{"version":7,"run_');
      final c = GameController(saveDirOverride: dir);
      await c.boot();
      expect(c.sim, isNull);
      expect(File('$dir/emberdelve_run.json').existsSync(), isFalse);
    });

    test('an old profile loads unchanged, sees the door, and gains nothing', () {
      final old = MetaState(embers: 321)..runsWon = 4;
      final json = jsonDecode(jsonEncode(old.toJson())) as Map<String, dynamic>;
      final back = MetaState.fromJson(json);
      expect(back.embers, 321);
      expect(back.isUnlocked('sounder'), isFalse);
      expect(back.unlockedCharacters, old.unlockedCharacters);
      expect(jsonEncode(back.toJson()), jsonEncode(json));
      final c = fresh()..meta = back;
      expect(c.deepOpen, isTrue);
      expect(fresh().deepOpen, isFalse);
    });

    test('felling Ysmere brings the Sounder up, outside the paid roster', () {
      final c = fresh()..meta.runsWon = 1;
      c.startEternal(character: 'warden', seed: 5);
      c.apply({'type': 'choose_boon', 'index': 0});
      final boss = c.sim!.map!['boss'] as int;
      c.sim!.map!['position'] = boss;
      combatBegin(c.sim!, 'ysmere', false, []);
      c.recordLedgerStats([
        {'type': 'encounter_started', 'enemy': 'ysmere'},
      ]);
      c.sim!.enemy!['hp'] = 1;
      c.apply({'type': 'roll'});
      c.apply({'type': 'assign', 'die': 1, 'action': 'attack'});
      expect(c.phase, 'run_won');
      expect(c.meta.isUnlocked('sounder'), isTrue);
      expect(c.meta.unlockedCharacters.contains('sounder'), isFalse);
      expect(c.meta.nameFor('sounder'), 'The Sounder');
      expect(c.deepStat('deep_fathom'), 1);
      expect(charactersOrder, hasLength(22));

      expect(c.endingOpen('remember'), isFalse);
      c.chooseEnding('remember');
      expect(c.pendingEnding, isNull);
      c.meta.bountyStats.addAll({'memory_1': 1, 'memory_2': 1, 'memory_3': 1});
      c.chooseEnding('remember');
      expect(c.pendingEnding, 'remember');
      expect(c.deepStat('ending_remember'), 1);

      c.descend();
      expect(c.fathom, 2);
      expect(c.pendingEnding, isNull);
    });

    test('two devices merge to the deeper record, never the sum', () {
      final a = MetaState()..bountyStats.addAll({'deep_fathom': 2, 'memory_1': 1});
      final b = MetaState()..bountyStats.addAll({'deep_fathom': 3, 'memory_2': 1});
      final m = mergeMetaStates(a, b);
      expect(m.bountyStats['deep_fathom'], 3);
      expect(m.bountyStats['memory_1'], 1);
      expect(m.bountyStats['memory_2'], 1);
    });
  });

  test('the roll sounds like what is in the hand', () {
    expect(AudioService.rollSoundFor(['d6', 'd6', 'd6']), 'dice_roll');
    expect(AudioService.rollSoundFor(['d8_blade', 'd6_ward', 'd6']), 'dice_iron');
    expect(AudioService.rollSoundFor(['d6_tide', 'd6', 'd6']), 'dice_glass');
    expect(AudioService.rollSoundFor([]), 'dice_roll');
  });
}
