// sim/daily.dart — daily-seed helper (v4, extended v0.187.0).
// SEALED SIM MODULE: pure Dart, no Flutter imports, no dart:io, no Random,
// and deliberately no DateTime.now() — the CALLER supplies the date, so this
// stays a pure function and everyone playing "today's run" gets the same seed.

import 'rng.dart';

/// Deterministic seed for the daily run of [year]-[month]-[day]. The caller
/// chooses the calendar convention; the shipped controller passes the
/// device's LOCAL date (owner decision v0.3.0 — see docs/m4-sim-contract.md).
/// Pure: same date -> same seed, on every device. Result in [1, 2^31-2].
int dailySeed(int year, int month, int day) {
  assert(month >= 1 && month <= 12, 'dailySeed: bad month');
  assert(day >= 1 && day <= 31, 'dailySeed: bad day');
  final m = month.toString().padLeft(2, '0');
  final d = day.toString().padLeft(2, '0');
  var seed = hashDomainString('emberdelve-daily:$year-$m-$d');
  if (seed == 0) seed = 1; // 0 is a fixed point of the LCG
  return seed;
}

/// Deterministic seed for the Weekly Delve of a given Monday-aligned week
/// index (see game/weekly.dart for the date→index math). Same week index ->
/// same seed on every device, forever. Result in [1, 2^31-2].
///
/// Namespaced apart from daily/custom seeds so a week and a day can never
/// collide onto the same delve. Pure, DateTime-free (the caller supplies the
/// index) — the sim stays a pure function, exactly like [dailySeed].
int weeklySeed(int weekIndex) {
  var seed = hashDomainString('emberdelve-weekly:$weekIndex');
  if (seed == 0) seed = 1; // 0 is a fixed point of the LCG
  return seed;
}

DateTime? _parseDailyIso(String? key) {
  if (key == null || key.length != 10) return null;
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  final dt = DateTime.utc(y, m, d);
  if (dt.year != y || dt.month != m || dt.day != d) return null;
  return dt;
}

/// Pure consecutive-day cadence update for Daily Delve completions (v0.187.0).
/// Caller supplies both local calendar keys (`YYYY-MM-DD`); never reads wall
/// clock. Replaying the same day keeps [previousChain] (at least 1); completing
/// the very next calendar day increments by 1; any gap resets cleanly to 1.
int dailyCadenceNext({
  required String? previousDate,
  required String currentDate,
  required int previousChain,
}) {
  final cur = _parseDailyIso(currentDate);
  if (cur == null) return previousChain > 0 ? previousChain : 1;
  final prev = _parseDailyIso(previousDate);
  if (prev == null) return 1;
  final diffDays = cur.difference(prev).inDays;
  if (diffDays == 0) return previousChain > 0 ? previousChain : 1;
  if (diffDays == 1) return (previousChain > 0 ? previousChain : 1) + 1;
  return 1;
}

/// Pure personal-best comparator for Daily Delve runs: deeper floor wins;
/// ties break by higher embers banked.
bool isBetterDailyRecord({
  required int floor,
  required int embers,
  required int bestFloor,
  required int bestEmbers,
}) {
  if (floor > bestFloor) return true;
  if (floor == bestFloor && embers > bestEmbers) return true;
  return false;
}
