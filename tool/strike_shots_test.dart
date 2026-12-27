// The foes' attack drawings on the real fight screen: wind-up, dash, blow.
//   STORE_OUT=dir FOES=ash_rat,ember_tyrant flutter test tool/strike_shots_test.dart
// STORE_SIZE=780x1560x2 sets the screen, DEPTH=0..1 the room.
import 'package:emberdelve/data/enemies.dart';
import 'package:emberdelve/sim/combat.dart';
import 'package:emberdelve/ui/motion.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/end_turn_util.dart';
import 'store_shots_test.dart' as store;

void main() {
  setUpAll(store.loadFonts);
  final foes = (store.env['FOES'] ?? 'ash_rat').split(',');
  testWidgets('strikes', (t) async {
    Motion.instance.update(setting: 'off');
    final c = await store.open(t);
    c.debugNextRunSeed = 11;
    c.startRun(character: 'kindler', boons: true, difficulty: 'easy');
    c.apply({'type': 'choose_boon', 'index': 1});
    while (c.phase == 'map') {
      final map = c.sim!.map!;
      c.apply({'type': 'choose_node', 'node': ((map['edges'] as Map)['${map['position']}'] as List).first});
    }
    for (final id in foes) {
      final def = enemyDef(id);
      combatBegin(c.sim!, id, def.elite, []);
      c.sim!.player['hp'] = c.sim!.player['max_hp'];
      c.sim!.enemy!['intent'] = {'kind': 'attack', 'amount': 9};
      final map = c.sim!.map!;
      final layers = (map['nodes'] as Map).keys.length;
      map['position'] = def.boss ? map['position'] : 1 + (layers * double.parse(store.env['DEPTH'] ?? '0')).floor();
      c.apply({'type': 'roll'});
      await store.settle(t, 2400);
      await store.snap(t, '${id}_0');
      await tapEndTurn(t);
      for (var i = 1; i <= 16; i++) {
        await t.pump(const Duration(milliseconds: 40));
        await store.snap(t, '${id}_${i.toString().padLeft(2, '0')}');
      }
      await store.settle(t, 1500);
    }
  }, timeout: const Timeout(Duration(minutes: 8)));
}
