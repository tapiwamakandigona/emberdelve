// lib/sim/minigames.dart — Pure-Dart playable sub-games for the Tavern & Forge.
// Zero Flutter or dart:io imports.
//
// 1. CinderRollGame: Push-your-luck tavern dice duel (first to 30 wins).
//    Roll 3 d6s. Any 1 busts the round pot. Pairs add +4, Triples double!
//    Bank to lock points or Push Your Luck to keep rolling.
// 2. AnvilStrikeGame: Timing-bar blacksmith forge sub-game (3 strikes).
//    Hit the golden core for PERFECT (+2 sparks), warm zone for GOOD (+1).
import 'dart:math' as math;

class CinderRollOutcome {
  final List<int> dice;
  final bool busted;
  final int rollPoints;
  final String? bonusLabel;
  const CinderRollOutcome({
    required this.dice,
    required this.busted,
    required this.rollPoints,
    this.bonusLabel,
  });
}

class CinderRollGame {
  static const int targetScore = 30;
  final math.Random _rng;
  int playerScore = 0;
  int houseScore = 0;
  int currentPot = 0;
  List<int> lastDice = const [6, 5, 4];
  String statusMessage = 'Tap ROLL to start! Avoid rolling a 1.';
  bool? playerWon;

  CinderRollGame({int seed = 188}) : _rng = math.Random(seed);

  bool get finished => playerWon != null;

  CinderRollOutcome rollPlayer() {
    if (finished) {
      return CinderRollOutcome(dice: lastDice, busted: false, rollPoints: 0);
    }
    final d = [(1 + _rng.nextInt(6)), (1 + _rng.nextInt(6)), (1 + _rng.nextInt(6))];
    lastDice = d;
    if (d.contains(1)) {
      currentPot = 0;
      statusMessage = 'Rolled a 1 — BUST! Tavern Keeper rolls...';
      _houseTurn();
      return CinderRollOutcome(dice: d, busted: true, rollPoints: 0);
    }
    var pts = d[0] + d[1] + d[2];
    String? bonus;
    if (d[0] == d[1] && d[1] == d[2]) {
      pts *= 2;
      bonus = 'TRIPLE ×2!';
    } else if (d[0] == d[1] || d[1] == d[2] || d[0] == d[2]) {
      pts += 4;
      bonus = 'PAIR +4!';
    }
    currentPot += pts;
    statusMessage = bonus != null
        ? '$bonus Pot is now $currentPot — Bank it or Push Your Luck!'
        : '+$pts to pot ($currentPot total). Bank it or roll again?';
    return CinderRollOutcome(
      dice: d,
      busted: false,
      rollPoints: pts,
      bonusLabel: bonus,
    );
  }

  void bankPot() {
    if (finished || currentPot <= 0) return;
    playerScore += currentPot;
    final banked = currentPot;
    currentPot = 0;
    if (playerScore >= targetScore) {
      playerWon = true;
      statusMessage = 'You banked +$banked and beat the Keeper! (+15 Embers)';
      return;
    }
    statusMessage = 'Banked +$banked! Keeper takes a turn...';
    _houseTurn();
  }

  void _houseTurn() {
    if (finished) return;
    var pot = 0;
    // House rolls up to 2 times, banking once pot >= 11 or enough to win.
    for (var attempt = 0; attempt < 2; attempt++) {
      final d = [(1 + _rng.nextInt(6)), (1 + _rng.nextInt(6)), (1 + _rng.nextInt(6))];
      if (d.contains(1)) {
        statusMessage = '$statusMessage Keeper busted!';
        return;
      }
      pot += d[0] + d[1] + d[2];
      if (pot >= 11 || houseScore + pot >= targetScore) break;
    }
    houseScore += pot;
    if (houseScore >= targetScore) {
      playerWon = false;
      statusMessage = 'Keeper banked +$pot and reached $houseScore. Try again!';
    } else {
      statusMessage = 'Keeper banked +$pot (Score $houseScore). Your roll!';
    }
  }
}

enum AnvilGrade { perfect, good, miss }

class AnvilStrikeResult {
  final AnvilGrade grade;
  final int sparksEarned;
  final bool finished;
  final int totalEmbersReward;
  const AnvilStrikeResult({
    required this.grade,
    required this.sparksEarned,
    required this.finished,
    required this.totalEmbersReward,
  });
}

class AnvilStrikeGame {
  static const int maxSwings = 3;
  int swingsUsed = 0;
  int sparks = 0;
  int perfectHits = 0;
  double sweetCenter = 0.50;
  double perfectHalfWidth = 0.08;
  double goodHalfWidth = 0.20;

  bool get finished => swingsUsed >= maxSwings;

  int get emberReward {
    if (sparks >= 6) return 25;
    if (sparks >= 4) return 18;
    if (sparks >= 2) return 12;
    return 5;
  }

  AnvilStrikeResult strike(double cursor01) {
    if (finished) {
      return AnvilStrikeResult(
        grade: AnvilGrade.miss,
        sparksEarned: 0,
        finished: true,
        totalEmbersReward: emberReward,
      );
    }
    final dist = (cursor01.clamp(0.0, 1.0) - sweetCenter).abs();
    swingsUsed++;
    late AnvilGrade grade;
    var earned = 0;
    if (dist <= perfectHalfWidth) {
      grade = AnvilGrade.perfect;
      earned = 2;
      perfectHits++;
      // Slightly tighten and shift the sweet spot for exciting mastery!
      perfectHalfWidth = (perfectHalfWidth - 0.012).clamp(0.05, 0.10);
      sweetCenter = swingsUsed == 1 ? 0.62 : 0.38;
    } else if (dist <= goodHalfWidth) {
      grade = AnvilGrade.good;
      earned = 1;
      sweetCenter = swingsUsed == 1 ? 0.56 : 0.44;
    } else {
      grade = AnvilGrade.miss;
      earned = 0;
    }
    sparks += earned;
    return AnvilStrikeResult(
      grade: grade,
      sparksEarned: earned,
      finished: finished,
      totalEmbersReward: finished ? emberReward : 0,
    );
  }
}
