// Wildfire's promises, checked against play: the battle plan's numbers for
// Glass Fang, Furnace, Chorus and Spire must be the numbers that land, and the
// guard line must say how much, how long and what follows.
import 'dart:io';

import 'package:emberdelve/game/awakening.dart';
import 'package:emberdelve/game/battle_plan.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/hunt.dart';
import 'package:emberdelve/game/wildfire.dart';
import 'package:emberdelve/meta/meta.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/combos.dart';
import 'package:emberdelve/sim/tactician.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every forecast in 60 Wildfire campaigns matches the blow', () {
    MetaStore.dirOverride = Directory.systemTemp.createTempSync().path;
    var turns = 0, furnace = 0, chorus = 0, spire = 0, fang = 0, charged = 0;
    final cast = ['gambler', 'runesmith', 'warden', 'kindler'];
    for (var seed = 65; seed < 125; seed++) {
      final c = GameController(
        saveDirOverride: Directory.systemTemp.createTempSync().path,
      )..debugNextRunSeed = seed;
      c.startRun(
        character: cast[seed % 4],
        boons: true,
        difficulty: 'normal',
      );
      c.selectOath(Oath.values[seed % 3], wild: true);
      for (var i = 0; i < 1500; i++) {
        final s = c.sim!;
        if (s.phase == 'player_turn' &&
            s.player['rolled'] != null &&
            (s.player['assigned'] as Map).isEmpty) {
          final h = c.hunt!;
          final chord = harmony(
            detectCombos((s.player['rolled'] as List).cast<int>()),
          );
          if (chord.furnace > 0) furnace++;
          if (chord.chorus > 0) chorus++;
          if (chord.spire > 0) spire++;
          final plan = BattlePlan(
            s,
            charged: h.charged,
            chargeBonus: h.bonus,
          );
          final moves = planTurn(s);
          for (final m in moves) {
            if (m['type'] == 'assign') {
              plan.add(m['die'] as int, m['action'] as String);
            }
          }
          for (final m in moves) {
            if (c.phase != 'player_turn') break;
            final wasCharged = m['die'] == h.charged && h.charged > 0;
            final ev = c.apply(m);
            for (final e in ev) {
              if (e['type'] == 'die_assigned') {
                final said = plan.moves.firstWhere((p) => p.die == e['die']);
                expect(e['value'], said.value, reason: 'seed $seed');
                if (wasCharged) charged++;
              }
            }
          }
          if (!plan.kills && c.phase == 'player_turn') {
            expect(c.sim!.player['hp'], plan.afterHp, reason: 'seed $seed');
            expect(c.sim!.enemy!['hp'], plan.endFoeHp, reason: 'seed $seed');
          }
          if (h.relic == Oath.fang) fang++;
          turns++;
          continue;
        }
        final cmd = botCmd(s);
        if (cmd == null) break;
        c.apply(cmd);
      }
    }
    // The sample must really contain what it claims to check.
    expect(turns, greaterThan(500));
    expect(charged, greaterThan(100));
    expect(fang, greaterThan(100));
    expect(furnace, greaterThan(5));
    expect(chorus, greaterThan(20));
    expect(spire, greaterThan(20));
  });

  testWidgets('the guard line says how much, how long and what is next', (
    t,
  ) async {
    late BuildContext context;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (x) {
            context = x;
            return const SizedBox();
          },
        ),
      ),
    );
    final foe = <String, Object?>{
      'id': 'ember_tyrant',
      'boss': true,
      'block': 28,
      'max_hp': 112,
      'pattern': [
        {'kind': 'attack', 'amount': 32},
      ],
    };
    final h = Hunt(0)
      ..eligible = true
      ..awake = true
      ..wild = true;
    final next = secondAct(foe)!.moves.first['amount'];
    expect(
      crownLine(context, foe, h),
      'GUARD 28 FADES THIS TURN · NEXT: KINGSFALL · CHARGE $next',
    );
    foe['block'] = 0;
    expect(crownLine(context, foe, h), 'NEXT: KINGSFALL · CHARGE $next');
    foe['act'] = 'Kingsfall';
    expect(crownLine(context, foe, h), isNull);
    h.wild = false;
    foe.remove('act');
    expect(crownLine(context, foe, h), isNull);
  });
}
