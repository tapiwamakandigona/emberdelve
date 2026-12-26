// lib/sim/bounties.dart — Pure-Dart Hearth Bounties (Quests) system.
// Zero Flutter or dart:io imports. Tracks bite-sized progression quests that
// reward Embers even on short sessions (no expiring timers, §Ethics compliant).

class BountyDef {
  final String id;
  final String title;
  final String subtitle;
  final String statKey;
  final int target;
  final int rewardEmbers;
  const BountyDef({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.statKey,
    required this.target,
    required this.rewardEmbers,
  });
}

const List<BountyDef> allBounties = [
  BountyDef(
    id: 'first_spark',
    title: 'First Spark',
    subtitle: 'Deal 20 total damage in fights.',
    statKey: 'damage_dealt',
    target: 20,
    rewardEmbers: 15,
  ),
  BountyDef(
    id: 'shield_wall',
    title: 'Shield Wall',
    subtitle: 'Build 15 total Block with your dice.',
    statKey: 'block_gained',
    target: 15,
    rewardEmbers: 15,
  ),
  BountyDef(
    id: 'lucky_pair',
    title: 'Lucky Pair',
    subtitle: 'Roll 3 Pairs, Triples, or Straights.',
    statKey: 'combos_rolled',
    target: 3,
    rewardEmbers: 20,
  ),
  BountyDef(
    id: 'monster_slayer',
    title: 'Monster Slayer',
    subtitle: 'Defeat 5 monsters in the delve.',
    statKey: 'fights_won',
    target: 5,
    rewardEmbers: 25,
  ),
  BountyDef(
    id: 'tavern_shark',
    title: 'Tavern Shark',
    subtitle: 'Win 2 rounds of Cinder Roll in the Tavern.',
    statKey: 'cinder_roll_wins',
    target: 2,
    rewardEmbers: 25,
  ),
  BountyDef(
    id: 'forge_apprentice',
    title: 'Forge Apprentice',
    subtitle: 'Land 3 Perfect hits in Anvil Strike.',
    statKey: 'anvil_perfects',
    target: 3,
    rewardEmbers: 25,
  ),
  BountyDef(
    id: 'deep_explorer',
    title: 'Deep Explorer',
    subtitle: 'Reach Floor 4 on any delve.',
    statKey: 'best_floor',
    target: 4,
    rewardEmbers: 30,
  ),
  BountyDef(
    id: 'heavy_hitter',
    title: 'Heavy Hitter',
    subtitle: 'Land a single hit of 10+ damage.',
    statKey: 'biggest_hit',
    target: 10,
    rewardEmbers: 30,
  ),
  BountyDef(
    id: 'crucible_breaker',
    title: 'Crucible Breaker',
    subtitle: 'Clear any Bonus Crucible level.',
    statKey: 'crucible_clears',
    target: 1,
    rewardEmbers: 35,
  ),
  BountyDef(
    id: 'cinder_champion',
    title: 'Cinder Champion',
    subtitle: 'Win 2 full delves.',
    statKey: 'runs_won',
    target: 2,
    rewardEmbers: 50,
  ),
];

BountyDef? bountyById(String id) {
  for (final b in allBounties) {
    if (b.id == id) return b;
  }
  return null;
}

int bountyProgress(BountyDef b, Map<String, int> stats) {
  final v = stats[b.statKey] ?? 0;
  return v < 0 ? 0 : (v > b.target ? b.target : v);
}

bool isBountyReady(BountyDef b, Map<String, int> stats, Set<String> claimed) =>
    !claimed.contains(b.id) && (stats[b.statKey] ?? 0) >= b.target;

List<BountyDef> claimableBounties(
  Map<String, int> stats,
  Set<String> claimed,
) => [
  for (final b in allBounties)
    if (isBountyReady(b, stats, claimed)) b,
];
