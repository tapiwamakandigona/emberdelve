import 'dart:math';
import '../sim/rng.dart';

enum Cast { strike, ward, melt }

enum Gift { echo, thorn, coal }

enum Stage { fight, chapel, anvil, won, lost }

class BellRun {
  BellRun(this.seed, {this.eclipse = false, this.shade = false}) {
    foe = health;
    roll();
  }
  final int seed;
  final bool eclipse, shade;
  String get hero => shade ? 'Nyx' : 'Ira';
  int ward(int i) => dice[i] + (shade ? 1 : 2);
  int get pairBonus => shade ? 8 : 5;
  int life = 24, room = 0, turn = 0, heat = 0, combos = 0;
  int foe = 20;
  Stage stage = Stage.fight;
  Gift? gift;
  int? engraving;
  int? locked;
  String log = 'Recover the stolen hour. A killing blow cancels the hit.';
  late List<int> dice;
  List<Cast> moves = List.filled(3, Cast.strike);
  bool get widow => eclipse || seed.isOdd;
  String get enemy => [
    'Vesper Moth',
    'The Sexton',
    widow ? 'Widow of Hours' : 'The Hollow King',
  ][room];
  int get health => [20, 26, 40][room] + (eclipse ? 4 : 0);
  int get intent =>
      [
        [7, 5, 9],
        [6, 11, 7],
        widow ? [12, 6, 10] : [8, 10, 13],
      ][room][turn % 3] +
      turn ~/ 3 * 3 +
      (eclipse ? 2 : 0) +
      (room == 2 ? heat : 0);
  int get armor => room == 1 && turn.isEven ? 3 : 0;
  int? get nextTone {
    if (preview.damage >= foe) {
      if (room == 2) return null;
      return Rng.create(seed, 'bell/${room + 1}/0').die(6);
    }
    return turn == 0 && room == 0 && !eclipse
        ? 5
        : Rng.create(seed, 'bell/$room/${turn + 1}').die(6);
  }

  void roll() {
    final rng = Rng.create(seed, 'bell/$room/$turn');
    dice = List.generate(3, (_) => rng.die(6));
    if (!eclipse && room == 0 && turn == 0) dice = [2, 3, 4];
    if (!eclipse && room == 0 && turn == 1) dice[0] = 5;
    if (engraving != null && dice[1] <= 2) dice[1] = engraving!;
    if (locked != null) dice[2] = locked!;
    moves = List.filled(3, Cast.strike);
  }

  void assign(int i, Cast move) {
    if (move == Cast.melt) {
      moves = moves.map((m) => m == Cast.melt ? Cast.strike : m).toList();
    }
    moves[i] = move;
  }

  int? get forged =>
      moves.contains(Cast.melt) ? 7 - dice[moves.indexOf(Cast.melt)] : null;
  int get toll => forged == null ? 0 : 1;
  // Each preview is a pure query. Only resolve consumes a turn.
  ({int damage, int guard, int loss, String chord, int bonus}) get preview {
    final hits = <int>[];
    int guard = 0;
    for (var i = 0; i < 3; i++) {
      if (moves[i] == Cast.strike) hits.add(dice[i]);
      if (moves[i] == Cast.ward) guard += ward(i);
    }
    hits.sort();
    final triple = hits.length == 3 && hits.toSet().length == 1;
    final pair = hits.toSet().length < hits.length;
    final run = hits.length == 3 && !pair && hits.last - hits.first == 2;
    final chord = triple
        ? 'Trinity'
        : run
        ? 'Scale'
        : pair
        ? 'Echo'
        : '';
    final bonus =
        (triple
            ? 14
            : run
            ? 7
            : pair
            ? pairBonus
            : 0) +
        (gift == Gift.echo && pair ? 5 : 0);
    if (gift == Gift.coal && forged != null) guard += 5;
    final counter = gift == Gift.thorn ? min(5, min(intent, guard)) : 0;
    final shield = room == 2 && widow && guard == 0 ? 5 : armor;
    final damage = max(
      0,
      hits.fold<int>(0, (a, b) => a + b) + bonus + counter - shield,
    );
    return (
      damage: damage,
      guard: guard,
      loss: damage >= foe ? 0 : max(0, intent - guard),
      chord: chord,
      bonus: bonus,
    );
  }

  void resolve() {
    if (stage != Stage.fight) return;
    final p = preview;
    final incoming = intent;
    if (p.bonus > 0) combos++;
    heat += toll;
    locked = forged;
    foe = max(0, foe - p.damage);
    life = max(0, life - p.loss);
    log =
        '${p.chord.isEmpty ? "Strike" : p.chord} · ${p.damage} dealt   /   ${foe == 0 ? "hit cancelled" : "$incoming incoming − ${min(incoming, p.guard)} blocked = ${p.loss} lost"}';
    if (life == 0) {
      stage = Stage.lost;
      return;
    }
    if (foe == 0) {
      stage = [Stage.chapel, Stage.anvil, Stage.won][room];
      return;
    }
    turn++;
    roll();
  }

  void advance({Gift? relic, int? face}) {
    if (stage == Stage.chapel && relic != null) {
      gift = relic;
    } else if (stage == Stage.anvil && (face == 4 || face == 6)) {
      engraving = face;
      if (face == 4) life = min(24, life + 7);
    } else {
      return;
    }
    stage = Stage.fight;
    room++;
    turn = 0;
    foe = health;
    log = locked == null
        ? 'The next bell sounds.'
        : 'Your forged $locked crossed the threshold.';
    roll();
  }
}
