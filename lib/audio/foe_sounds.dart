// lib/audio/foe_sounds.dart — what each foe sounds like, from its id alone.
//
// Five bodies, five voices. Ids are matched on whole words, the same
// vocabulary combat_pose.dart uses for strikes and idles. Pure: no players.

enum FoeBody { flesh, stone, shell, spirit, wet }

const _words = <FoeBody, Set<String>>{
  FoeBody.spirit: {
    'wisp', 'shade', 'wraith', 'mote', 'sprite', 'stalker', 'moth', 'widow',
    'hag', 'matriarch', 'hierophant', 'cantor', 'king', 'ember', 'reaper',
    'ashfall',
  },
  FoeBody.stone: {
    'golem', 'colossus', 'hulk', 'ogre', 'brute', 'basalt', 'sentinel',
    'warden', 'regent', 'bellows', 'knight', 'marshal', 'tyrant', 'ram',
    'weighmaster', 'lancer',
  },
  FoeBody.shell: {
    'beetle', 'tick', 'snail', 'crawler', 'urchin', 'mites', 'shell',
  },
  FoeBody.wet: {'eel', 'silt', 'maw', 'serpent', 'wyrm', 'ysmere', 'unpaid'},
};

/// Shell and wet win over the generic words: an ember_beetle is a beetle.
FoeBody foeBody(String id) {
  final parts = id.split('_').toSet();
  for (final body in [
    FoeBody.shell,
    FoeBody.wet,
    FoeBody.stone,
    FoeBody.spirit,
  ]) {
    if (_words[body]!.any(parts.contains)) return body;
  }
  return FoeBody.flesh;
}

String hitSoundFor(String id) => switch (foeBody(id)) {
  FoeBody.stone => 'hit_stone',
  FoeBody.shell => 'hit_shell',
  FoeBody.spirit => 'hit_spirit',
  FoeBody.wet => 'hit_wet',
  FoeBody.flesh => 'enemy_hit',
};

String voiceFor(String id) => switch (foeBody(id)) {
  FoeBody.stone => 'foe_rumble',
  FoeBody.shell => 'foe_skitter',
  FoeBody.spirit => 'foe_hiss',
  FoeBody.wet || FoeBody.flesh => 'foe_growl',
};

/// Pitch for the nth blow of a turn: it climbs a little with each die, so a
/// full hand sounds like a build-up, and never repeats the same sample twice.
double strikeRate(int nth, int salt) =>
    (1 + .035 * nth.clamp(0, 7)) * (1 + const [0, .025, -.03, .015, -.015][salt % 5]);
