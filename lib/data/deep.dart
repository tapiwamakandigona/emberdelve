// data/deep.dart — The Eternal Descent (content for the city under the kiln).
// CONTENT AS DATA, ZERO LOGIC.
//
// Everything here lives in its OWN tables on purpose. `diceOrder`,
// `relicsOrder`, `enemiesOrder` and `eventsOrder` feed seeded draws, so
// appending to them would re-roll every shared seed, daily and saved run.
// The Deep's tables are only drawn from while `run['deep']` is set.
// Lookups (`dieDef`, `relicDef`, `enemyDef`, `eventDef`, `characterDef`) read
// both worlds, so UI code never has to care where an id came from.
//
// Central rule: KEEP. A die you leave unspent on purpose holds its face into
// the next turn and gains an Echo. Every foe, die and relic below either
// rewards that patience or punishes it.
//
// Die mods added for the Deep (resolved in sim/assignment.dart and
// sim/combat.dart):
//   echo_bonus=N  +N extra Echo each time the die is kept
//   twin=N        +N while another die shows the same face
//   chill=N       an attack lowers the foe's shown hit by N this turn
//   mirror=true   counts as the last spent die's face when that is higher
//   hp_cost=N     spending it costs N HP (never below 1)
//   grows_to=id   becomes the next die after every won fight
//
// Relic hooks added for the Deep:
//   keep_cap=N    keep N more dice each turn
//   echo_flat=N   +N Echo each time any die is kept
//   echo_rungs=N  Echo can build N more times
//   keep_block=N  gain N block for each die kept
//   exact_heal=N  an exact kill heals N
//   ignite_flat=N triples apply N more Burn
//   straight_block=N  a straight grants N block, once a turn
//   fight_cost=N  every fight starts N HP down (never below 1)

import 'dice.dart';
import 'enemies.dart';
import 'events.dart';
import 'relics.dart';

/// Echo gained each time a die is kept, before relics and die mods.
const int echoStep = 3;

/// How many times one die's Echo can build before it rings.
const int echoRungs = 2;

/// Dice a direct descent adds to the delver's own.
const List<String> eternalKit = ['d6_forged', 'd8', 'd8_steady', 'd10'];

/// Dice every delver may keep per turn below the kiln.
const int deepKeep = 2;

// ---------------------------------------------------------------------------
// Dice
// ---------------------------------------------------------------------------

/// Reward and shop pool below. The grown seeds are left out: they are earned.
const List<String> deepDiceOrder = [
  'd4_seed',
  'd6_tide',
  'd8_twin',
  'd8_rime',
  'd8_mirror',
  'd10_rime',
  'd10_hollow',
  'd12_nadir',
];

const Map<String, DieDef> deepDice = {
  'd4_seed': DieDef(
    'd4_seed',
    'Sleeping Seed',
    4,
    tier: 2,
    mods: {'grows_to': 'd6_seed'},
  ),
  'd6_seed': DieDef(
    'd6_seed',
    'Stirring Seed',
    6,
    tier: 2,
    mods: {'grows_to': 'd8_seed', 'attack_bonus': 1, 'block_bonus': 1},
  ),
  'd8_seed': DieDef(
    'd8_seed',
    'Waking Seed',
    8,
    tier: 2,
    mods: {'grows_to': 'd10_seed', 'attack_bonus': 1, 'block_bonus': 1},
  ),
  'd10_seed': DieDef(
    'd10_seed',
    'Risen Seed',
    10,
    tier: 3,
    mods: {'grows_to': 'd12_seed', 'attack_bonus': 2, 'block_bonus': 2},
  ),
  'd12_seed': DieDef(
    'd12_seed',
    'Crowned Seed',
    12,
    tier: 3,
    mods: {'min_value': 3, 'attack_bonus': 3, 'block_bonus': 3},
  ),
  'd6_tide': DieDef(
    'd6_tide',
    'Tidal Ember',
    6,
    tier: 2,
    mods: {'echo_bonus': 2},
  ),
  'd8_twin': DieDef('d8_twin', 'Twinned Coal', 8, tier: 2, mods: {'twin': 4}),
  'd8_rime': DieDef(
    'd8_rime',
    'Rime Coal',
    8,
    tier: 2,
    mods: {'chill': 3},
    forgeTo: ['d10_rime'],
  ),
  'd8_mirror': DieDef(
    'd8_mirror',
    'Looking-Glass',
    8,
    tier: 2,
    mods: {'mirror': true},
  ),
  'd10_rime': DieDef('d10_rime', 'Rime Core', 10, tier: 3, mods: {'chill': 5}),
  'd10_hollow': DieDef(
    'd10_hollow',
    'Hollow Core',
    10,
    tier: 3,
    mods: {'attack_bonus': 6, 'block_bonus': 6, 'hp_cost': 2},
  ),
  'd12_nadir': DieDef(
    'd12_nadir',
    'Nadir Core',
    12,
    tier: 3,
    mods: {'min_value': 3, 'echo_bonus': 3},
  ),
};

// ---------------------------------------------------------------------------
// Relics
// ---------------------------------------------------------------------------

const List<String> deepRelicsOrder = [
  'sounding_line',
  'salt_bell',
  'moth_in_amber',
  'patient_stone',
  'black_pearl',
  'brine_censer',
  'glass_abacus',
  'unlit_crown',
];

const Map<String, RelicDef> deepRelics = {
  'sounding_line': RelicDef(
    'sounding_line',
    'Sounding Line',
    'Keep one more die each turn.',
    {'keep_cap': 1},
  ),
  'salt_bell': RelicDef(
    'salt_bell',
    'Salt Bell',
    'Kept dice gain 1 more Echo.',
    {'echo_flat': 1},
  ),
  'moth_in_amber': RelicDef(
    'moth_in_amber',
    'Moth in Amber',
    'Echo can build a third time before it rings.',
    {'echo_rungs': 1},
  ),
  'patient_stone': RelicDef(
    'patient_stone',
    'Patient Stone',
    'Each die you keep grants 4 block.',
    {'keep_block': 4},
  ),
  'black_pearl': RelicDef(
    'black_pearl',
    'Black Pearl',
    'Exact kills heal 5.',
    {'exact_heal': 5},
  ),
  'brine_censer': RelicDef(
    'brine_censer',
    'Brine Censer',
    'Triples apply 3 more Burn.',
    {'ignite_flat': 3},
  ),
  'glass_abacus': RelicDef(
    'glass_abacus',
    'Glass Abacus',
    'A straight grants 7 block, once a turn.',
    {'straight_block': 7},
  ),
  'unlit_crown': RelicDef(
    'unlit_crown',
    'Unlit Crown',
    'Attacks deal +3. Every fight starts 3 HP down.',
    {'attack_flat': 3, 'fight_cost': 3},
  ),
};

// ---------------------------------------------------------------------------
// Foes
// ---------------------------------------------------------------------------

/// What a foe does to the dice you play. The sim applies these inside the
/// same resolver the preview reads, so a shown number always includes them.
enum FoeTrait {
  /// Strikes for less than N land for half.
  shell,

  /// No strike lands for more than N.
  swarm,

  /// Every die you keep adds N to its next hit.
  hungry,

  /// Your heaviest strike becomes its guard, up to N.
  mirror,

  /// Your first spent die each turn is worth N less.
  tax,

  /// Match your attack and block totals within 2 on N turns and it lets you
  /// pass without a kill.
  scales,
}

class FoeAct {
  final String name;
  final String tip;

  /// Opens at the first turn that starts with HP at or under this percent.
  final int below;
  final FoeTrait? trait;
  final int n;
  final List<Intent> pattern;
  const FoeAct(
    this.name,
    this.tip, {
    required this.below,
    this.trait,
    this.n = 0,
    required this.pattern,
  });
}

/// A foe's opening trait plus any later acts (bosses).
class DeepFoe {
  final FoeTrait? trait;
  final int n;
  final String line;
  final String act;
  final List<FoeAct> acts;
  const DeepFoe({
    this.trait,
    this.n = 0,
    required this.line,
    this.act = '',
    this.acts = const [],
  });
}

const List<String> deepEnemiesOrder = [
  'bell_mites',
  'tithe_eel',
  'silt_walker',
  'glass_cantor',
  'drowned_sentinel',
  'weighmaster',
  'the_unpaid',
  'ysmere',
  'first_ember',
];

const Map<String, EnemyDef> deepEnemies = {
  'bell_mites': EnemyDef(
    'bell_mites',
    'Bell Mites',
    91,
    pattern: [
      Intent('attack', 31),
      Intent('attack', 36),
      Intent('attack_block', 27, 12),
    ],
  ),
  'tithe_eel': EnemyDef(
    'tithe_eel',
    'Tithe Eel',
    101,
    pattern: [
      Intent('attack', 32),
      Intent('attack_block', 28, 18),
      Intent('attack', 39),
    ],
  ),
  'silt_walker': EnemyDef(
    'silt_walker',
    'Silt Walker',
    106,
    pattern: [Intent('attack', 35), Intent('counter', 5), Intent('attack', 43)],
  ),
  'glass_cantor': EnemyDef(
    'glass_cantor',
    'Glass Cantor',
    94,
    fromLayer: 3,
    pattern: [
      Intent('attack', 34),
      Intent('charge', 51, 25),
      Intent('attack', 32),
    ],
  ),
  'drowned_sentinel': EnemyDef(
    'drowned_sentinel',
    'Drowned Sentinel',
    79,
    fromLayer: 3,
    pattern: [Intent('attack', 36), Intent('block', 22), Intent('attack', 42)],
  ),
  'weighmaster': EnemyDef(
    'weighmaster',
    'The Weighmaster',
    149,
    elite: true,
    pattern: [
      Intent('attack', 36),
      Intent('attack_block', 32, 20),
      Intent('attack', 45),
    ],
  ),
  'the_unpaid': EnemyDef(
    'the_unpaid',
    'The Unpaid',
    134,
    elite: true,
    pattern: [
      Intent('attack', 40),
      Intent('charge', 59, 30),
      Intent('attack', 38),
    ],
  ),
  'ysmere': EnemyDef(
    'ysmere',
    'Ysmere, Who Keeps Count',
    235,
    boss: true,
    pattern: [
      Intent('attack', 38),
      Intent('attack_block', 34, 22),
      Intent('charge', 62, 32),
    ],
  ),
  'first_ember': EnemyDef(
    'first_ember',
    'The First Ember',
    269,
    boss: true,
    pattern: [
      Intent('attack', 39),
      Intent('attack', 45),
      Intent('attack_block', 35, 25),
    ],
  ),
};

const Map<String, DeepFoe> deepFoes = {
  'bell_mites': DeepFoe(
    trait: FoeTrait.swarm,
    n: 8,
    line: 'A thousand small bodies. No blow kills more than a handful.',
  ),
  'tithe_eel': DeepFoe(
    trait: FoeTrait.hungry,
    n: 4,
    line: 'It eats what you save. Keep dice only when you can take the hit.',
  ),
  'silt_walker': DeepFoe(
    line: 'It waits for your hand to move. On the riposte turn, keep.',
  ),
  'glass_cantor': DeepFoe(
    trait: FoeTrait.mirror,
    n: 16,
    line: 'It sings your heaviest strike back as a wall.',
  ),
  'drowned_sentinel': DeepFoe(
    trait: FoeTrait.shell,
    n: 9,
    line: 'Light blows slide off the plate. Let a die ring first.',
  ),
  'weighmaster': DeepFoe(
    trait: FoeTrait.scales,
    n: 3,
    line: 'It does not want you dead. It wants the sum to come out even.',
  ),
  'the_unpaid': DeepFoe(
    trait: FoeTrait.tax,
    n: 5,
    line: 'The first die of every turn goes to the debt. Pay with a small one.',
  ),
  'ysmere': DeepFoe(
    trait: FoeTrait.mirror,
    n: 14,
    act: 'The Count',
    line: '“Every roll anyone ever made is down here. I counted them.”',
    acts: [
      FoeAct(
        'High Water',
        'She feeds on what you keep now. Spend, or guard what you save.',
        below: 66,
        trait: FoeTrait.hungry,
        n: 4,
        pattern: [
          Intent('attack', 42),
          Intent('counter', 7),
          Intent('attack', 46),
        ],
      ),
      FoeAct(
        'Last Light',
        'Her plate is shut. Only heavy strikes land whole. Break the charge.',
        below: 33,
        trait: FoeTrait.shell,
        n: 8,
        pattern: [
          Intent('charge', 68, 34),
          Intent('attack', 46),
          Intent('block', 25),
        ],
      ),
    ],
  ),
  'first_ember': DeepFoe(
    trait: FoeTrait.swarm,
    n: 12,
    act: 'Kindled',
    line: '“Someone always carries me up. Someone always brings me back.”',
    acts: [
      FoeAct(
        'Unspent',
        'It takes a share of your first die. Lead with a small one.',
        below: 66,
        trait: FoeTrait.tax,
        n: 6,
        pattern: [
          Intent('attack', 46),
          Intent('charge', 68, 34),
          Intent('attack_block', 38, 22),
        ],
      ),
      FoeAct(
        'Eternal',
        'Nothing is held back. Two blows, then it draws breath.',
        below: 33,
        pattern: [
          Intent('attack', 49),
          Intent('attack', 54),
          Intent('counter', 8),
        ],
      ),
    ],
  ),
};

/// The boss at the bottom of each fathom. Ysmere first, the Ember after.
String deepBoss(int fathom) => fathom.isOdd ? 'ysmere' : 'first_ember';

// ---------------------------------------------------------------------------
// Rooms
// ---------------------------------------------------------------------------
//
// Effects added for the Deep:
//   debt_fights / debt_attack   a contract: the next N foes hit for M more
//   memory=N                    find memory N (three exist)
//   gain_deep_relic=1           random unowned relic from the Deep's table

/// Opens only after you win a fight while a kept die is ringing.
const String listeningDoor = 'listening_door';

const List<String> deepEventsOrder = [
  'drowned_library',
  'the_broker',
  'bell_diver',
  'seed_vault',
  'empty_table',
  'cold_kiln',
  'wall_of_names',
  listeningDoor,
];

const Map<String, EventDef> deepEvents = {
  'drowned_library': EventDef(
    'drowned_library',
    'The Drowned Library',
    'Shelves of clay tablets under a foot of clear water. Each one is a list '
        'of rolls. The last line on every tablet is still wet.',
    [
      OptionDef('Read until your hands go numb (-6 hp, a memory)', {
        'hp': -6,
        'memory': 1,
      }),
      OptionDef('Dry off by your own fire (heal 25%)', {'heal_pct': 25}),
      OptionDef('Leave the count alone', {}),
    ],
  ),
  'the_broker': EventDef(
    'the_broker',
    'The Broker',
    'A clerk with no face slides a contract across the counter. The ink is '
        'already your name.',
    [
      OptionDef('Sign for a Nadir Core (next 2 foes hit for +4)', {
        'gain_die': 'd12_nadir',
        'debt_fights': 2,
        'debt_attack': 4,
      }),
      OptionDef('Sign for 60 gold (next foe hits for +3)', {
        'gold': 60,
        'debt_fights': 1,
        'debt_attack': 3,
      }),
      OptionDef('Fold the paper and walk', {}),
    ],
  ),
  'bell_diver': EventDef(
    'bell_diver',
    'The Bell Diver',
    'A brass diving bell hangs over a black shaft. Something inside is '
        'knocking, slowly, in threes.',
    [
      OptionDef('Let it out (-5 hp, gain a Tidal Ember)', {
        'hp': -5,
        'gain_die': 'd6_tide',
      }),
      OptionDef('Sell the chain (+28 gold)', {'gold': 28}),
      OptionDef('Knock back and go', {}),
    ],
  ),
  'seed_vault': EventDef(
    'seed_vault',
    'The Seed Vault',
    'Dice sleep in rows of black soil, each the size of a tooth. The '
        'gardener is long gone. The watering is not.',
    [
      OptionDef('Take one (gain a Sleeping Seed)', {'gain_die': 'd4_seed'}),
      OptionDef('Eat one (+5 max hp)', {'max_hp': 5}),
    ],
  ),
  'empty_table': EventDef(
    'empty_table',
    'The Empty Table',
    'A table laid for one. The stakes are out already: something of theirs, '
        'something of yours.',
    [
      OptionDef('Sit down (lose a random die, gain a relic)', {
        'lose_random_die': 1,
        'gain_deep_relic': 1,
      }),
      OptionDef('Take the cutlery (+20 gold)', {'gold': 20}),
      OptionDef('Leave the chair as it is', {}),
    ],
  ),
  'cold_kiln': EventDef(
    'cold_kiln',
    'The Cold Kiln',
    'The first kiln, older than the one above. It has been out so long the '
        'soot has turned to glass.',
    [
      OptionDef('Light it with blood (-9 hp, +8 max hp)', {
        'hp': -9,
        'max_hp': 8,
      }),
      OptionDef('Rest against the bricks (heal 30%)', {'heal_pct': 30}),
    ],
  ),
  'wall_of_names': EventDef(
    'wall_of_names',
    'The Wall of Names',
    'Every delver who made it this far cut a name here. Yours is already on '
        'the wall. The cut is very old.',
    [
      OptionDef('Trace the letters (-3 max hp, a memory)', {
        'max_hp': -3,
        'memory': 2,
      }),
      OptionDef('Count the names (+24 embers)', {'embers': 24}),
      OptionDef('Look away', {}),
    ],
  ),
  listeningDoor: EventDef(
    listeningDoor,
    'The Listening Door',
    'It heard your die ringing. Stone folds back from a room that is on no '
        'map, and somebody in it says your name the way it was cut.',
    [
      OptionDef('Step inside (a memory and a relic)', {
        'memory': 3,
        'gain_deep_relic': 1,
      }),
      OptionDef('Ask it to mend you (heal 60%)', {'heal_pct': 60}),
    ],
  ),
};

/// Death lines for the Deep.
const List<String> deepInsights = [
  'A kept die is worth more next turn. A dead delver keeps nothing. Block '
      'first, then save.',
  'Read the trait beside a foe’s name. It decides which dice to spend and '
      'which to hold.',
  'Two kept dice showing the same face are half a triple. Reroll the rest '
      'toward them.',
  'Shells want one heavy strike. Swarms want many light ones.',
  'On a riposte turn, keep your dice instead of swinging. They come back '
      'louder.',
];

/// What the three memories say, in order.
const List<String> deepMemories = [
  'The city did not drown. They let the water in, to keep the kiln from '
      'being found again.',
  'You have been here before. Every delver who climbs out forgets the '
      'bottom. The Ember sees to that.',
  'The first delver never came home with the ember. The ember came home '
      'with the first delver.',
];

/// How a descent can end. The third needs all three memories.
typedef Ending = ({String id, String title, String choice, String text});
const List<Ending> endings = [
  (
    id: 'carry',
    title: 'Carried Up',
    choice: 'Carry the light up',
    text:
        'You climb with it cupped in both hands. The village is warm all '
        'winter. In spring somebody asks what is under the kiln, and you '
        'find you cannot say.',
  ),
  (
    id: 'leave',
    title: 'Left Burning',
    choice: 'Leave it burning',
    text:
        'You set it back in the soot and shut the grate. The dark down here '
        'has a lamp now. On the way up you count your steps, and this time '
        'the number stays with you.',
  ),
  (
    id: 'remember',
    title: 'The Last Roll',
    choice: 'Tell it your name',
    text:
        'It knows the name. It has always known. You put your dice down on '
        'the wet stone, all of them, and for the first time since the first '
        'delver nobody picks them up.',
  ),
];
