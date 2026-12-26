import 'package:emberdelve/game/bell.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the seed 24 Echo Glass route wins at two life', () {
    final r = BellRun(24);
    expect(r.preview.damage, 16);
    r.assign(0, Cast.melt);
    r.assign(2, Cast.ward);
    expect(r.preview.loss, 1);
    r.resolve();
    expect(r.dice, [5, 1, 5]);
    r.assign(1, Cast.ward);
    r.resolve();
    r.resolve();
    expect(r.stage, Stage.chapel);
    r.advance(relic: Gift.echo);
    r.assign(1, Cast.melt);
    r.assign(2, Cast.ward);
    r.resolve();
    expect(r.preview.bonus, 10);
    r.assign(1, Cast.ward);
    r.resolve();
    r.resolve();
    expect(r.stage, Stage.anvil);
    r.advance(face: 4);
    expect(r.intent, 10);
    r.resolve();
    r.resolve();
    expect(r.life, 2);
    expect(r.nextTone, isNull);
    r.resolve();
    expect(r.stage, Stage.won);
    expect(r.life, 2);
    expect(r.combos, 4);
  });
  test('previews neither consume rolls nor mispredict the next room', () {
    for (int seed = 1; seed <= 80; seed++) {
      final r = BellRun(seed, eclipse: true);
      final copy = BellRun(seed, eclipse: true);
      expect(copy.dice, r.dice);
      r.assign(0, Cast.melt);
      r.assign(2, Cast.melt);
      expect(r.moves.where((m) => m == Cast.melt), hasLength(1));
      final forged = r.forged;
      if (seed.isEven) r.foe = 1;
      final lead = r.nextTone;
      final plan = r.preview;
      expect(r.preview, plan);
      r.resolve();
      expect(r.life, 24 - plan.loss);
      if (r.stage == Stage.chapel) r.advance(relic: Gift.coal);
      expect(r.dice.first, lead);
      expect(r.dice.last, forged);
      expect(r.heat, 1);
    }
  });
  test(
    'relic effects cap retaliation and allow a melt to break widow armor',
    () {
      final r = BellRun(25)
        ..room = 2
        ..gift = Gift.thorn
        ..dice = [6, 6, 6];
      expect(r.preview.damage, 27);
      for (int i = 0; i < 3; i++) {
        r.assign(i, Cast.ward);
      }
      expect(r.preview.damage, 5);
      r.gift = Gift.coal;
      r.assign(0, Cast.melt);
      r.assign(1, Cast.strike);
      r.assign(2, Cast.strike);
      expect(r.preview.guard, 5);
      expect(r.preview.damage, 17);
    },
  );
  test('Nyx trades defense for pairs and an unblocked hit can end a run', () {
    final r = BellRun(25, shade: true)
      ..dice = [2, 2, 1]
      ..life = 7;
    expect(r.ward(2), 2);
    expect(r.preview.bonus, 8);
    r.resolve();
    expect(r.stage, Stage.lost);
    expect(r.log, contains('7 lost'));
  });
}
