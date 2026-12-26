// Curated routes use the sealed simulation's existing configuration only.
// Keep the original three IDs/seeds intact for saved clear records.
import '../sim/crucible_levels.dart' as original;
import '../sim/crucible_levels.dart' show CrucibleLevelDef;

export '../sim/crucible_levels.dart' show CrucibleLevelDef;

const List<CrucibleLevelDef> crucibleLevels = [
  ...original.crucibleLevels,
  CrucibleLevelDef(
    id: 'glassway',
    name: 'Level 4: The Glassway',
    badge: 'NORMAL · 6 FLOORS',
    description: 'A new short route for practising your next delver and dice build.',
    ruleLine: 'Normal difficulty · 6 floors · +45 bonus Embers on every clear',
    seed: 18904,
    difficulty: 'normal',
    shortRoad: true,
    bonusEmbers: 45,
  ),
  CrucibleLevelDef(
    id: 'hearthward',
    name: 'Level 5: Hearthward',
    badge: 'EASY · 9 FLOORS',
    description: 'Take the long road at an easier pace, with time to grow your pool.',
    ruleLine: 'Easy difficulty · 9 floors · +50 bonus Embers on every clear',
    seed: 18905,
    difficulty: 'easy',
    shortRoad: false,
    bonusEmbers: 50,
  ),
  CrucibleLevelDef(
    id: 'last_lantern',
    name: 'Level 6: The Last Lantern',
    badge: 'NORMAL · 9 FLOORS',
    description: 'A fresh full-length descent. Build a pool that can go the distance.',
    ruleLine: 'Normal difficulty · 9 floors · +70 bonus Embers on every clear',
    seed: 18906,
    difficulty: 'normal',
    shortRoad: false,
    bonusEmbers: 70,
  ),
];

CrucibleLevelDef? crucibleById(String? id) {
  for (final level in crucibleLevels) {
    if (level.id == id) return level;
  }
  return null;
}
