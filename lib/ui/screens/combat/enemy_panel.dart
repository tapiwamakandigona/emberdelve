// lib/ui/screens/combat/enemy_panel.dart — part of screens.dart (see library header there).
// HUD band: enemy panel (plate, HP, statuses, tutorial help).
// Extracted from combat_screen.dart 2026-07-26 (remaining-work §7);
// mechanical, behaviour-preserving. Same library: private access is
// unchanged and no public API moved.
part of '../../screens.dart';

extension _CombatEnemyPanelBand on _CombatScreenState {
  /// The caption under the foe's HP: act, its rule for your dice, and in
  /// Wildfire how long the opening guard lasts and what comes after it.
  String _foeLabel(BuildContext context, Map enemy, int hp, int turn) {
    final rule = foeRule(context, enemy);
    if (enemy['act'] != null) {
      final roman = const ['I', 'II', 'III', 'IV'][
          enemy['acts'] == null ? 1 : enemy['act_no'] as int? ?? 0];
      return [
        '$roman • ${enemy["act"]}',
        rule ?? 'TURN $turn',
      ].join(' • ');
    }
    if (rule != null) return rule;
    final crown = crownLine(context, enemy, widget.c.hunt);
    if (crown != null) return crown;
    return inTheRed(hp, enemy['max_hp'] as int)
        ? 'ENEMY HP · NEARLY SPENT · TURN $turn'
        : 'ENEMY HP · TURN $turn';
  }

  Widget _enemyPanel(BuildContext context, _Hud h) {
    final enemy = h.enemy;
    final enemyHp = h.enemyHp;
    final compact = h.compact;
    return // Enemy header: name + HP (intent lives on the stage, over the enemy).
    RepaintBoundary(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          Space.l,
          compact ? Space.s : Space.l,
          Space.l,
          compact ? Space.xs : Space.s,
        ),
        child: Panel(
          key: TourAnchors.of('foe_panel'),
          accent: enemy['boss'] == true ? EmberColors.kindBoss : null,
          padding: EdgeInsets.all(compact ? Space.s : Space.m),
          child: Column(
            children: [
              Row(
                children: [
                  if (enemy['boss'] == true)
                    const Padding(
                      padding: EdgeInsets.only(right: Space.s),
                      child: Icon(
                        Icons.local_fire_department,
                        size: 18,
                        color: EmberColors.kindBoss,
                      ),
                    ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        tr(context, enemy['name'] as String),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EmberText.h2.copyWith(
                          color: enemy['boss'] == true
                              ? EmberColors.kindBoss
                              : enemy['elite'] == true
                              ? EmberColors.kindElite
                              : EmberColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Enemy pattern and oath',
                    child: GestureDetector(
                      key: const ValueKey('foe-notes'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _fieldNotes(context, widget.c),
                      child: const SizedBox(
                        width: 36,
                        height: 26,
                        child: Icon(Icons.auto_stories_outlined,
                            size: 19, color: EmberColors.gold),
                      ),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: _diceBand,
                    builder: (context, _) {
                      final live = widget.c.sim;
                      // Keep the title at the same size throughout the turn.
                      return Visibility(
                        visible: live?.player['rolled'] != null &&
                            !_rerollMode && !_encounterOver,
                        maintainSize: true,
                        maintainState: true,
                        maintainAnimation: true,
                        child: TextButton(
                          key: const ValueKey('battle-plan'),
                          onPressed: _busy || _playingPlan ? null : _openPlan,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(48, 28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Plan'),
                        ),
                      );
                    },
                  ),
                  // Replayable how-to-play (v0.3.10): the tutorial used to
                  // show once, ever — a tester considered REINSTALLING to
                  // see it again. This reopens the same overlay any time.
                  // Reads the input lock, so it listens to _uiTick like
                  // the rest of the input surfaces.
                  ValueListenableBuilder<int>(
                    valueListenable: _uiTick,
                    builder: (context, _, _) => Semantics(
                      label: tr(context, 'How to play'),
                      button: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _busy || _tutStep >= 0 ? null : _restartTutorial,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: Space.s,
                            vertical: Space.xs,
                          ),
                          child: Icon(
                            Icons.help_outline,
                            size: 20,
                            color: EmberColors.textDim,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.s),
              // v0.87.0 The Guttering Foe: inside the shared 30% rule the
              // bar turns gold — the player's good-news colour — and the
              // caption says so. StatBar's semantics speak the label, so
              // screen readers hear the tell for free.
              StatBar(
                value: enemyHp,
                max: enemy['max_hp'] as int,
                block: enemy['block'] as int? ?? 0,
                color: inTheRed(enemyHp, enemy['max_hp'] as int)
                    ? EmberColors.gold
                    : EmberColors.danger,
                label: _foeLabel(context, enemy, enemyHp, h.turn),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
