// lib/ui/screens/combat/tray.dart — part of screens.dart (see library header there).
// HUD band: the dice tray and its scale-to-fit chips.
// Extracted from combat_screen.dart 2026-07-26 (remaining-work §7);
// mechanical, behaviour-preserving. Same library: private access is
// unchanged and no public API moved.
part of '../../screens.dart';

extension _CombatTrayBand on _CombatScreenState {
  Widget _traySection(BuildContext context, _Hud h) {
    final dice0 = h.dice0;
    final rolled = h.rolled;
    final assigned = h.assigned;
    final maxed = h.maxed;
    final chipScale = h.chipScale;
    final trayViewH = h.trayViewH;
    final trayScrolls = h.trayScrolls;
    return // Dice tray (its call-outs are drawn by _trayCallouts, outside the
    // inert dim; in reroll mode taps pick the unassigned dice to risk —
    // assigned dice never join the selection).
    // Bounded + scrollable: a fat late-run pool can wrap to many rows, so
    // past ~2 rows the tray scrolls instead of squeezing the stage out and
    // overflowing the column on short screens.
    Padding(
      key: TourAnchors.of(TourBeats.pick),
      padding: const EdgeInsets.symmetric(horizontal: Space.l),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (rolled != null && !h.compact)
                Builder(
                  builder: (context) {
                    final combos = detectCombos(rolled);
                    if (combos.pairs.isEmpty &&
                        !combos.hasTriple &&
                        !combos.hasStraight) {
                      return const SizedBox.shrink();
                    }
                    final badges = <({String label, IconData icon, Color color})>[
                      if (combos.pairs.isNotEmpty)
                        (
                          label: tr(
                            context,
                            'PAIR +{bonus}',
                            args: {'bonus': combos.pairs.length * 2},
                          ),
                          icon: Icons.auto_awesome,
                          color: EmberColors.gold,
                        ),
                      if (combos.hasTriple)
                        (
                          label: tr(context, 'TRIPLE · BURN'),
                          icon: Icons.local_fire_department,
                          color: EmberColors.ember,
                        ),
                      if (combos.hasStraight)
                        (
                          label: tr(
                            context,
                            // The sim pays it next turn; this turn's reroll
                            // still costs a pip.
                            'STRAIGHT · FREE REROLL NEXT TURN',
                          ),
                          icon: Icons.bolt,
                          color: EmberColors.success,
                        ),
                    ];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: Space.xs),
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey('synergy-pop-$_rollGen-${badges.length}'),
                        tween: Tween(begin: Motion.instance.reduced ? 1.0 : 0.82, end: 1.0),
                        duration: Motion.instance.reduced
                            ? Duration.zero
                            : const Duration(milliseconds: 240),
                        curve: Curves.easeOutBack,
                        builder: (context, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: Wrap(
                          key: const ValueKey('tray-synergy-banner'),
                          alignment: WrapAlignment.center,
                          spacing: Space.xs,
                          runSpacing: Space.xs,
                          children: [
                            for (final b in badges)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: Space.s,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      b.color.withValues(alpha: 0.24),
                                      b.color.withValues(alpha: 0.10),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: b.color.withValues(alpha: 0.85),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: b.color.withValues(alpha: 0.26),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(b.icon, size: 11, color: b.color),
                                    const SizedBox(width: 4),
                                    // The longest translation shrinks a
                                    // touch rather than leave the phone.
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          b.label,
                                          maxLines: 1,
                                          style: EmberText.micro.copyWith(
                                            color: b.color,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ConstrainedBox(
                // Keyed: the badge above and the pill below come and go, and
                // an unkeyed scroll view would be rebuilt beside its old self
                // with one controller on both (resize, unfold).
                key: const ValueKey('tray-dice'),
                constraints: BoxConstraints(maxHeight: trayViewH),
                child: SingleChildScrollView(
                  controller: _trayScroll,
                  physics: _RowSnapPhysics(80 * chipScale + Space.s),
                  // LFP-1: flying dice must be able to draw outside the
                  // tray while inbound; only clip when the tray truly
                  // scrolls (then folded rows must stay hidden).
                  clipBehavior: trayScrolls ? Clip.hardEdge : Clip.none,
                  // Selection rides the dice band (see [_wireBands]), so
                  // tapping a die repaints the tray alone.
                  child: Wrap(
                    spacing: Space.s,
                    runSpacing: Space.s,
                    alignment: WrapAlignment.center,
                    children: [
                      for (var i = 1; i <= dice0.length; i++)
                        KeyedSubtree(
                          // LFP-2a: slot geometry for the assign ghost.
                          key: _chipKeys.putIfAbsent(i, GlobalKey.new),
                          child: _trayChip(
                            chipScale,
                            DieChip(
                              dice0[i - 1],
                              skin: widget.c.activeRunSkin,
                              run: widget.c.state?['run'] as Map?,
                              value: rolled != null ? rolled[i - 1] : null,
                              assigned: assigned['$i'] != null,
                              selected: _rerollMode
                                  ? _rerollSel.contains(i)
                                  : selected == i,
                              maxed: maxed != null && maxed[i - 1],
                              contribution: _assignedValue[i],
                              flight: true, // LFP-1: thrown, not refreshed
                              onSettle: Haptics.light, // LFP-1b rattle
                              rollToken: _rollGen * 4096 + (_reflyGen[i] ?? 0),
                              // 50 ms cascade so the tumble reads left-to-right.
                              tumbleDelayMs: (i - 1) * 50,
                              // v0.3.1 F1/F2: selection is pure UI state, so dice
                              // stay tappable during choreography; a spent die
                              // answers with an explicit call-out instead of
                              // silently eating the tap.
                              onTap: rolled == null
                                  ? null
                                  : assigned['$i'] != null
                                  ? () => _note(
                                      'ALREADY ASSIGNED',
                                      color: EmberColors.textDim,
                                      icon: Icons.do_not_disturb_alt,
                                    )
                                  : _rerollMode
                                  ? () => _ui(
                                      () => _rerollSel.contains(i)
                                          ? _rerollSel.remove(i)
                                          : _rerollSel.add(i),
                                    )
                                  : () {
                                      Haptics.light();
                                      _ui(
                                        () =>
                                            selected = selected == i ? null : i,
                                      );
                                      if (selected != null) {
                                        widget.c.tourMoment(
                                          TourMoment.diePicked,
                                        );
                                      }
                                    },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // Fold indicator: an explicit "+N" pill under the last whole
              // row — replaces the fade+chevron that read as a glitch over
              // half-cut dice (owner feedback 2026-07-24). It is a control,
              // not only a hint: a tap turns the tray to the next page.
              if (trayScrolls) _foldPill(h),
            ],
          ),
        ],
      ),
    );
  }

  /// The rows of a folded tray, from its scroll position: how many dice sit
  /// above and below the whole rows on screen.
  ({int first, int visible, int above, int below}) _trayPage(_Hud h) {
    final rowH = 80 * h.chipScale + Space.s;
    final visible = ((h.trayViewH + Space.s) / rowH).round();
    final rows = (h.dice0.length / h.dicePerRow).ceil();
    final first = _trayScroll.hasClients
        ? (_trayScroll.offset / rowH).round().clamp(0, rows - visible)
        : 0;
    return (
      first: first,
      visible: visible,
      above: first * h.dicePerRow,
      below: math.max(0, h.dice0.length - (first + visible) * h.dicePerRow),
    );
  }

  /// Scroll the tray so [row] is its top row (or as near as it goes).
  void _trayTo(int row) {
    if (!_trayScroll.hasClients) return;
    final h = _hud(context);
    if (h == null) return;
    final to = (row * (80 * h.chipScale + Space.s)).clamp(
      0.0,
      _trayScroll.position.maxScrollExtent,
    );
    if (Motion.instance.reduced) {
      _trayScroll.jumpTo(to);
    } else {
      _trayScroll.animateTo(
        to,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// Once every die on screen is spent, turn a folded tray to the next open
  /// die. Without this the turn looks finished while a die is still unused.
  void _revealOpenDie() {
    final h = _hud(context);
    if (h == null || !h.trayScrolls || h.rolled == null) return;
    final page = _trayPage(h);
    // Live, not h.assigned: an attack is still being presented here, and the
    // presentation holds the hand as it was before the blow.
    final spent = (widget.c.state?['player'] as Map?)?['assigned'] as Map?;
    final open = [
      for (var i = 0; i < h.dice0.length; i++)
        if (spent?['${i + 1}'] == null) i ~/ h.dicePerRow,
    ];
    if (open.isEmpty) return;
    final last = page.first + page.visible;
    if (open.any((row) => row >= page.first && row < last)) return;
    _trayTo(open.firstWhere((row) => row >= last, orElse: () => open.first));
  }

  /// "+N" with a down arrow while dice wait below, an up arrow on the last
  /// page. The whole strip takes the tap; the pill itself is 22 dp tall.
  Widget _foldPill(_Hud h) => AnimatedBuilder(
    animation: _trayScroll,
    builder: (context, _) {
      final page = _trayPage(h);
      final down = page.below > 0;
      final count = down ? page.below : page.above;
      void turn() {
        Haptics.light();
        _trayTo(down ? page.first + page.visible : 0);
      }

      return Semantics(
        button: true,
        excludeSemantics: true,
        label:
            '$count more ${count == 1 ? 'die' : 'dice'} '
            '${down ? 'below' : 'above'}, show ${count == 1 ? 'it' : 'them'}',
        onTap: turn,
        child: GestureDetector(
          key: const ValueKey('tray-fold-pill'),
          behavior: HitTestBehavior.opaque,
          onTap: turn,
          child: Container(
            width: double.infinity,
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.only(top: Space.xs),
            child: Container(
              height: _CombatScreenState._trayPeek - Space.xs,
              padding: const EdgeInsets.symmetric(horizontal: Space.m),
              decoration: BoxDecoration(
                color: EmberColors.raised,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: EmberColors.line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '+$count',
                    style: EmberText.label.copyWith(
                      color: EmberColors.textPrimary,
                    ),
                  ),
                  Icon(
                    down ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up,
                    size: 14,
                    color: EmberColors.textDim,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  /// C0-03 + C1-02: the tray lane. Its call-outs rest in the strip between
  /// the HP bar and the dice, beside the "YOUR HP" caption — never on the HP
  /// numerals, the bar, the dice or a sprite — at >= 12 sp. The layer sits
  /// OUTSIDE the tray's inert dim (see build), so a reward read on the
  /// killing blow never fades with the dice, and it ignores pointers.
  Widget _trayCallouts(BuildContext context, _Hud h) => IgnorePointer(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.l),
      child: LayoutBuilder(
        builder: (context, box) {
          final scaler = MediaQuery.textScalerOf(context);
          _noteScaler = scaler;
          final caption = TextPainter(
            text: const TextSpan(
              text: _CombatScreenState._playerHpLabel,
              style: EmberText.micro,
            ),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final lane = TrayLane.measure(
            trayWidth: box.maxWidth,
            gapAbove: h.compact ? Space.s : Space.m,
            caption: caption.size,
            barGap: Space.xs,
            minNoteScale:
                ReadoutLanes.minNoteSp / _CombatScreenState._trayNoteSize,
          );
          caption.dispose();
          _trayLane = lane;
          // Scoped to _fxTick (see the stage layers).
          return RepaintBoundary(
            child: ValueListenableBuilder<int>(
              valueListenable: _fxTick,
              builder: (context, _, _) => Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final n in _notes.where((n) => n.lane == _NoteLane.tray))
                    if (lane.place(
                          _noteSize(
                            n.text,
                            icon: n.icon != null,
                            fontSize: _CombatScreenState._trayNoteSize,
                          ),
                          squeeze: n.squeezed,
                        )
                        case final at?)
                      Positioned(
                        // The lane's one slot, held for the note's whole life:
                        // it never jumps, and nothing else shares it.
                        key: ValueKey('tray-note-slot-${n.id}'),
                        left: at.box.left,
                        top: at.box.top,
                        width: at.box.width,
                        height: at.box.height,
                        // C4-01: on the victory banner's first frame the
                        // lane fades out (it is never under the banner).
                        child: _victoryClear(
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: TextPop(
                              key: ValueKey('note-${n.id}'),
                              text: n.text,
                              color: n.color,
                              icon: n.icon,
                              fontSize: _CombatScreenState._trayNoteSize,
                              duration: n.life,
                              rise: at.rise,
                              overshoot: at.overshoot,
                              onDone: () => _fxUpdate(() => _retire(n)),
                            ),
                          ),
                          fade: VictoryBeat.clear,
                        ),
                      ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  /// Chips shrink together once the pool outgrows the tray's row budget so
  /// more dice stay visible per row (FittedBox keeps taps + semantics).
  Widget _trayChip(double scale, DieChip chip) => scale == 1.0
      ? chip
      : SizedBox(
          width: 64 * scale,
          height: 80 * scale,
          child: FittedBox(fit: BoxFit.contain, child: chip),
        );
}

/// A folded tray rests only on whole rows, so a short drag can't leave every
/// die half cut or make the pill skip a row.
class _RowSnapPhysics extends ScrollPhysics {
  final double row;
  const _RowSnapPhysics(this.row, {super.parent});

  @override
  _RowSnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _RowSnapPhysics(row, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    // A fling carries on for about 150 ms of its speed, then settles.
    final to = (((position.pixels + velocity * 0.15) / row).round() * row)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    // Half a dp off is settled: the tray ignores taps until this ends, and
    // the next die must answer well inside 400 ms (docs/design-system.md).
    const tolerance = Tolerance(distance: 0.5, velocity: 10);
    if ((to - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      SpringDescription.withDampingRatio(
        mass: 0.5,
        stiffness: Motion.instance.reduced ? 10000 : 800,
      ),
      position.pixels,
      to,
      velocity,
      tolerance: tolerance,
    );
  }
}
