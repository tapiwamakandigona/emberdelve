// lib/ui/die_material.dart — what each die is made of.
//
// Paint only. A die's name and mods already say what it does; the material
// lets a player tell iron from ice in a hand of ten without reading. Used
// under the default skin only, and the ink is chosen for contrast on the body.
import '../data/dice.dart';
import '../data/skins.dart';

DieSkinDef _m(String id, int body, int ink) =>
    DieSkinDef(id, id, '', costEmbers: 0, bodyArgb: body, inkArgb: ink);

final _iron = _m('iron', 0xFFA9B4C6, 0xFF151A24);
final _brass = _m('brass', 0xFFE8BE72, 0xFF2A1804);
final _ember = _m('ember', 0xFFF6A35C, 0xFF331003);
final _slate = _m('slate', 0xFFB6BFB4, 0xFF161C18);
final _rime = _m('rime', 0xFFB4E6FF, 0xFF07263A);
final _tidal = _m('tide', 0xFF8FE0D2, 0xFF04302B);
final _glass = _m('glass', 0xFFD5C9FF, 0xFF1F1140);
final _nadir = _m('nadir', 0xFF5FB5AE, 0xFF021C1E);
final _hollow = _m('hollow', 0xFF9A7FC4, 0xFF16062C);
final _seed = _m('seed', 0xFFB9D98A, 0xFF14260A);
final _twin = _m('twin', 0xFFF0C7C0, 0xFF35100D);

/// Null for a plain die, which stays bone.
DieSkinDef? materialFor(DieDef d) {
  if (d.mods.isEmpty) return null;
  final id = d.id;
  if (id.contains('rime')) return _rime;
  if (id.contains('tide')) return _tidal;
  if (id.contains('nadir')) return _nadir;
  if (id.contains('hollow')) return _hollow;
  if (id.contains('seed')) return _seed;
  if (id.contains('mirror')) return _glass;
  if (id.contains('twin')) return _twin;
  if (d.mods['attack_only'] == true) return _brass;
  if (d.mods['block_only'] == true) return _iron;
  if (d.mods['on_max_bonus'] != null) return _ember;
  if (d.mods['min_value'] != null) return _slate;
  if (d.mods['attack_bonus'] != null) return _brass;
  return _iron;
}
