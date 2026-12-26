// lib/sim/crucible_levels.dart — Pure-Dart Bonus Crucible Levels (new curated
// seeded gauntlet stages with distinct themes, modifiers, and ember payouts).

class CrucibleLevelDef {
  final String id;
  final String name;
  final String badge;
  final String description;
  final String ruleLine;
  final int seed;
  final String difficulty;
  final bool shortRoad;
  final int bonusEmbers;
  const CrucibleLevelDef({
    required this.id,
    required this.name,
    required this.badge,
    required this.description,
    required this.ruleLine,
    required this.seed,
    required this.difficulty,
    required this.shortRoad,
    required this.bonusEmbers,
  });
}

const List<CrucibleLevelDef> crucibleLevels = [
  CrucibleLevelDef(
    id: 'magma_foundry',
    name: 'Level 1: Magma Foundry',
    badge: 'FAST RUN · 6 FLOORS',
    description:
        'A blazing entry gauntlet built for fast combo chains and quick rewards.',
    ruleLine: 'Easy pace · High combo rhythm · +25 Bonus Embers on clear',
    seed: 18801,
    difficulty: 'easy',
    shortRoad: true,
    bonusEmbers: 25,
  ),
  CrucibleLevelDef(
    id: 'obsidian_spire',
    name: 'Level 2: Obsidian Spire',
    badge: 'TACTICAL · 6 FLOORS',
    description:
        'Tighter fights where blocking telegraphed strikes turns the tide.',
    ruleLine: 'Normal pace · Smart block & reroll mastery · +40 Bonus Embers',
    seed: 18802,
    difficulty: 'normal',
    shortRoad: true,
    bonusEmbers: 40,
  ),
  CrucibleLevelDef(
    id: 'cinder_throne',
    name: 'Level 3: The Cinder Throne',
    badge: 'BOSS GAUNTLET · 9 FLOORS',
    description:
        'The full nine-floor descent against the fiercest foes in the dark.',
    ruleLine: 'Full 9 floors · Maximum ember glory · +60 Bonus Embers on clear',
    seed: 18803,
    difficulty: 'normal',
    shortRoad: false,
    bonusEmbers: 60,
  ),
];

CrucibleLevelDef? crucibleById(String? id) {
  if (id == null) return null;
  for (final l in crucibleLevels) {
    if (l.id == id) return l;
  }
  return null;
}
