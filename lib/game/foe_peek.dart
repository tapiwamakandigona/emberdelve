// lib/game/foe_peek.dart — who waits in a room the delver could enter next.
//
// The sim picks a room's foe when the door opens. This asks a throwaway copy
// of the run instead, so the map can show the real answer without spending a
// roll: the live run, its rng streams, saves and shared seeds are untouched.
import '../sim/sim.dart';

/// Foe id behind each of [nodes] that holds a fight. Rooms without one are
/// left out. Empty unless the run is standing on the map.
Map<int, String> peekFoes(Sim sim, Iterable<int> nodes) {
  if (sim.phase != 'map') return const {};
  final kinds = (sim.map!['nodes'] as Map);
  final out = <int, String>{};
  for (final node in nodes) {
    final kind = (kinds['$node'] as Map?)?['kind'];
    if (kind != 'fight' && kind != 'elite' && kind != 'boss') continue;
    final copy = Sim.restore(sim.snapshot())
      ..apply({'type': 'choose_node', 'node': node});
    final id = copy.enemy?['id'];
    if (id is String) out[node] = id;
  }
  return out;
}
