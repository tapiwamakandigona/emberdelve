// lib/ui/screens/event_screen.dart — part of screens.dart (see library header there).
part of '../screens.dart';

/// v0.92.0 The Counted Draught: rewrite the 'heal N%' token in an event
/// option label to the counted heal — the sim's own arithmetic
/// (runEventChoose: max_hp*pct~/100 through `_heal`'s overheal cap) via
/// [healPreview], so the third healing station stops asking for percentage
/// math. Full HP reads 'heals nothing'. Labels without the token pass
/// through unchanged; data files stay difficulty-agnostic prose.
String countedOptionLabel(GameController c, OptionDef o) {
  final pct = (o.effects['heal_pct'] as int?) ?? 0;
  final sim = c.sim;
  if (pct <= 0 || sim == null) return o.label;
  final h = healPreview(sim, (sim.player['max_hp'] as int) * pct ~/ 100);
  return o.label.replaceFirst(
    RegExp(r'heal \d+%'),
    h == 0 ? 'heals nothing' : 'heal $h HP',
  );
}

class EventScreen extends StatelessWidget {
  final GameController c;
  const EventScreen(this.c, {super.key});
  @override
  Widget build(BuildContext context) {
    // Same stale-frame guard as ShopScreen: event is null right after
    // event_choose while the cross-fade is still showing this screen.
    final eventId = c.state?['event'] as String?;
    if (eventId == null) return const SizedBox.shrink();
    final def = eventDef(eventId);
    // v0.180.0 The Shorter Scroll: on short screens (320×568 class) the
    // 96 px scroll glyph pushed three-line prose under the fold (43 px of
    // scroll for the longest rooms). A smaller glyph and a tighter top gap
    // let every room's prose sit whole above the pinned choices.
    final short = MediaQuery.sizeOf(context).height < 640;
    // Where there is room for it, the event is a place and not an icon.
    final sceneTall = _roomHeight(context) < 100
        ? 0.0
        : MediaQuery.sizeOf(context).height * .38;
    final scene = sceneTall < 120 ? null : Art.eventScene(eventId);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (scene == null)
          _RoomBackdrop(c.inDeep ? 'deep' : 'event', dim: .2)
        else
          Align(
            alignment: Alignment.topCenter,
            child: _RoomArt(scene, key: const ValueKey('event-scene'), height: sceneTall + 80),
          ),
        Column(
          children: [
            _TopBar(c),
            // Tablet clamp (v0.26.0): HUD stays full-width, content columns cap
            // at kMaxContentWidth so 800dp tablets don't stretch the buttons.
            Expanded(
              child: ContentClamp(
                child: Column(
                  children: [
                    SizedBox(
                      height: scene != null
                          ? sceneTall * .82
                          : _roomHeight(context) > 0
                          ? _roomHeight(context, tall: 110) * .7
                          : short
                          ? Space.m
                          : Space.xl,
                    ),
                    // Long event prose scrolls on short screens; the choice buttons stay
                    // pinned in the thumb zone below.
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.l,
                        ),
                        child: Column(
                          children: [
                            if (def.id == 'ember_wardens_rest')
                              RepaintBoundary(
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: 1),
                                  duration: Motion.instance.reduced
                                      ? Duration.zero
                                      : const Duration(milliseconds: 1600),
                                  builder: (_, v, _) => CustomPaint(
                                    size: Size(
                                      short ? 120 : 294,
                                      short ? 56 : 137,
                                    ),
                                    painter: _WardenMemorial(v),
                                  ),
                                ),
                              )
                            else if (scene == null)
                              Image.asset(
                                Art.eventIcon(def.id),
                                width: short ? 56 : 96,
                                height: short ? 56 : 96,
                                filterQuality: FilterQuality.medium,
                              ),
                            SizedBox(height: short ? Space.m : Space.l),
                            Text(
                              def.name,
                              style: EmberText.h1,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: Space.m),
                            Text(
                              def.text,
                              style: EmberText.body,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.m),
                    for (var i = 0; i < def.options.length; i++)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Space.l,
                          0,
                          Space.l,
                          Space.m,
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          child: EmberButton(
                            countedOptionLabel(c, def.options[i]),
                            // Options the sim would reject render DISABLED instead of
                            // inviting a tap that only spawns a "Not enough gold" toast
                            // (2026-07-24: a 0-gold peddler showed a glowing primary
                            // "Buy (35 gold)" CTA). Mirrors runEventChoose's validation.
                            primary: i == 0 && _legal(def.options[i].effects),
                            // Icon telegraphs the option's payoff/risk at a glance
                            // (wordiness pass 2026-07-24).
                            icon: _optionIcon(def.options[i].effects),
                            onTap: _legal(def.options[i].effects)
                                ? () => c.apply({
                                    'type': 'event_choose',
                                    'option': i + 1,
                                  })
                                : null,
                          ),
                        ),
                      ),
                    const SizedBox(height: Space.s),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Same legality rules as the sim's runEventChoose: gold cost must be
  /// coverable, and lose_random_die needs a pool above the floor of 3.
  bool _legal(Map<String, Object> e) {
    final goldDelta = (e['gold'] as int?) ?? 0;
    final gold = ((c.state!['run'] as Map)['gold'] as int?) ?? 0;
    if (goldDelta < 0 && gold + goldDelta < 0) return false;
    if (e['lose_random_die'] == 1 &&
        ((c.state!['player'] as Map)['dice'] as List).length <= 3) {
      return false;
    }
    return true;
  }

  /// The dominant effect of an option, as an icon: cost (HP) beats reward so
  /// risky picks read as risky.
  IconData? _optionIcon(Map<String, Object> e) {
    if ((e['hp'] as int? ?? 0) < 0) return Icons.heart_broken;
    if (e.containsKey('lose_random_die')) return Icons.do_not_disturb_on;
    if (e.containsKey('gain_die') || e.containsKey('gain_random_die')) {
      return Icons.casino;
    }
    if (e.containsKey('debt_fights')) return Icons.history_edu;
    if (e.containsKey('memory')) return Icons.menu_book;
    if (e.containsKey('gain_random_relic') ||
        e.containsKey('gain_deep_relic')) {
      return Icons.auto_awesome;
    }
    if (e.containsKey('heal_pct')) return Icons.healing;
    if (e.containsKey('max_hp')) return Icons.favorite;
    if (e.containsKey('gold') || e.containsKey('gold_after')) return Icons.paid;
    if (e.containsKey('embers')) return Icons.local_fire_department;
    return null; // walk away / no effect: keep the button quiet
  }
}

// ---------------------------------------------------------------------------
// Summary — death/victory ledger leads with GAINS (fair-death pillar)
// ---------------------------------------------------------------------------
