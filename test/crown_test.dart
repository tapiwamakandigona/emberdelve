import 'package:emberdelve/game/awakening.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/hunt.dart';
import 'package:emberdelve/game/wildfire.dart';
import 'package:emberdelve/sim/combos.dart';
import 'package:emberdelve/sim/sim.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Crown is visible guard, only on Wildfire bosses, and Fang breaks five',
    () {
      for (final wild in [true, false]) {
        for (final boss in [true, false]) {
          for (final oath in Oath.values) {
            final s = Sim(42)
              ..enemy = {
                'id': 'ember_tyrant',
                'hp': 101,
                'max_hp': 101,
                'block': 0,
                'boss': boss,
              };
            final h = Hunt(0)
              ..awake = true
              ..wild = wild
              ..relic = oath;
            wildfire(s, h, [
              {'type': 'encounter_started'},
            ]);
            expect(
              s.enemy!['block'],
              wild && boss ? (oath == Oath.fang ? 20 : 25) : 0,
            );
          }
        }
      }
    },
  );
  test(
    'Turn two installs the advertised opening even above half health only in Wildfire',
    () {
      for (final wild in [true, false]) {
        final s = Sim(42)
          ..turn = 2
          ..enemy = {
            'id': 'ember_tyrant',
            'hp': 98,
            'max_hp': 101,
            'block': 0,
            'boss': true,
            'pattern': [
              {'kind': 'attack', 'amount': 32},
            ],
          };
        final intended = secondAct(s.enemy!)!;
        final events = <Map<String, Object?>>[
          {'type': 'turn_started'},
          {'type': 'intent_shown', 'kind': 'block', 'amount': 28},
        ];
        awakenTurn(s, Oath.shield, events, wildfire: wild);
        if (wild) {
          expect(s.enemy!['act'], 'Kingsfall');
          expect(s.enemy!['intent'], intended.moves.first);
          expect(events.last, containsPair('threshold', 23));
        } else {
          expect(s.enemy!['act'], isNull);
        }
      }
    },
  );
  test(
    'Furnace rescues Gambler 73, Chorus and Spire stack, reroll rebuilds spent hand',
    () async {
      final c = GameController()..debugNextRunSeed = 73;
      c.startRun(character: 'gambler', boons: true);
      c.selectOath(Oath.fang, wild: true);
      c.apply({'type': 'choose_boon', 'index': 2});
      c.apply({'type': 'choose_node', 'node': 2});
      final s = c.sim!, h = c.hunt!..bankLevel = 1;
      List<int> roll(List<int> faces, {bool reroll = false}) {
        final combos = detectCombos(faces);
        s.player.addAll({
          'rolled': faces,
          'rolled_max': [for (final v in faces) v == 4],
          'combo_bonus': combos.bonus,
          'assigned': <String, String>{},
        });
        wildfire(s, h, [
          {'type': reroll ? 'risky_reroll' : 'dice_rolled'},
        ]);
        return s.player['combo_bonus'] as List<int>;
      }

      expect(roll([4, 4, 4, 3, 4]), [0, 0, 0, 24, 0]);
      expect(h.charged, 4);
      expect(h.chain, contains('Furnace'));
      h.spent = true;
      h.charged = 0;
      expect(roll([1, 1, 1, 2, 3, 4, 5, 5], reroll: true), [
        0,
        0,
        0,
        0,
        0,
        0,
        7,
        3,
      ]);
      expect(h.charged, 0);
      expect(roll([1, 1, 2, 2], reroll: true), [1, 1, 1, 1]);
      await c.flushSaves();
    },
  );
}
