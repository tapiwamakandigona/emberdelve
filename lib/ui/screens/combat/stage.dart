// lib/ui/screens/combat/stage.dart — part of screens.dart (see library header there).
// HUD band: the sprite stage — hero vs enemy, lunges, fx overlays.
// Extracted from combat_screen.dart 2026-07-26 (remaining-work §7);
// mechanical, behaviour-preserving. Same library: private access is
// unchanged and no public API moved.
part of '../../screens.dart';

/// Experimental loop C0-01: a painted body fills about the middle 60% of its
/// frame, so its front sits this fraction of the frame width off-centre.
const double _foeBodyHalf = 0.30;

/// C0-01: floor left between the foe's front and the delver's front when the
/// foe's dash lands on its strike mark (logical px).
const double _foeStrikeGap = 10.0;

/// How far a foe dashes, given the floor between the bodies and how far its
/// drawn strike reaches past them. The tip lands just inside the delver. It
/// always covers at least a third of the floor, so a long reach still charges.
@visibleForTesting
double foeDash({
  required double gap,
  required double bodyFront,
  required double strikeFront,
}) {
  final past = strikeFront - bodyFront - _foeStrikeGap - 12;
  return past <= 0 ? gap : math.max(gap / 3, gap - past);
}

extension _CombatStageBand on _CombatScreenState {
  Widget _stageSection(BuildContext context, _Hud h) {
    final enemy = h.enemy;
    final intent = h.intent;
    final compact = h.compact;
    return // The stage: hero (left) vs enemy (right), animated sprite loops.
    // LFP-2a: while a die is selected, the stage shows what assigning it
    // will actually resolve for — modifiers, combos and relics included —
    // so the number is on screen BEFORE the tap, not discovered on the
    // HP bar afterwards.
    RepaintBoundary(
      child: _stage(
        enemy,
        intent,
        compact: compact,
        identity: buildIdentity(h.dice0),
        // Evaluated inside the preview's own ValueListenableBuilder so
        // selecting a die repaints the badge, not the whole stage.
        preview: () {
          // Read LIVE state, not this section's snapshot: the stage does
          // not listen to the dice tick, so a captured `rolled` would go
          // stale the moment the pool is rerolled.
          final live = _hud(context);
          if (_rerollMode && _rerollSel.isNotEmpty) {
            final sim = widget.c.sim;
            if (sim == null) return null;
            final odds = rerollChances(sim, _rerollSel);
            if (odds == null) return 'Pick 1 or 2 dice to see odds';
            String pct(int n) => '${(100 * n / odds.outcomes).round()}%';
            return 'Pair ${pct(odds.pairs)}   Triple ${pct(odds.triples)}   Straight ${pct(odds.straights)}';
          }
          if (live == null ||
              selected == null ||
              live.rolled == null ||
              _rerollMode) {
            return null;
          }
          final a = _assignPreview(
            live.player,
            live.enemy,
            selected!,
            'attack',
          );
          final b = _assignPreview(live.player, live.enemy, selected!, 'block');
          return [
            if (a >= 0) 'ATTACK +$a',
            if (b >= 0) 'BLOCK +$b',
            if (_keeps && widget.c.sim!.enemy != null)
              'KEEP +${echoAfterKeep(widget.c.sim!, selected!)}',
          ].join('  ·  ');
        },
      ),
    );
  }

  /// Hero vs enemy, bottom-aligned on a grounded floor plane (shadow
  /// ellipses); lunges slide the combatant toward the other side, knockback
  /// nudges away, deaths dissolve into embers. Damage numbers pop over the
  /// stage; the enemy's next intent floats above it as an icon badge.
  Widget _stage(
    Map enemy,
    Map intent, {
    bool compact = false,
    required RunBuildIdentity identity,
    required String? Function() preview,
  }) {
    final enemyId = enemy['id'] as String? ?? '';
    final big = enemy['boss'] == true || enemy['elite'] == true;
    // Tablets have the room, so the bodies grow with the stage.
    final page = MediaQuery.sizeOf(context);
    final grow = page.width >= 600 && page.height >= 900
        ? 1.7
        : page.width >= 360 && page.height >= 740
        ? 1.18
        : 1.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.xl),
      // Clip.none so sprites/badges can animate past their own boxes, but the
      // intent badge's lift is clamped to the stage's real headroom below —
      // on a squeezed stage the old fixed -44 pushed it clear out of the
      // stage and over the enemy HP bar (owner screenshot 2026-07-24).
      child: LayoutBuilder(
        builder: (context, box) {
          // Never taller than the room: a late pool squeezes the stage, and a
          // boss used to stand on its own HP panel.
          double fit(double h) => box.maxHeight.isFinite
              ? math.min(h, math.max(64.0, box.maxHeight - Space.l))
              : h;
          final heroH = fit(compact ? 72.0 : 104.0 * grow);
          final enemyH = fit(
            compact ? (big ? 96.0 : 72.0) : (big ? 128.0 : 96.0) * grow,
          );
          // Space above the enemy sprite's top edge inside the stage (the
          // combatants row is pinned to the stage floor below). A negative
          // lift pushes the badge DOWN onto the sprite when the stage is
          // shorter than the sprite itself — never up over the HP panel.
          final headroom = box.maxHeight - Space.s - enemyH;
          final badgeLift = headroom.isFinite ? math.min(44.0, headroom) : 44.0;
          // Experimental loop C0-03: one plan decides where every transient
          // stage text rests (lib/ui/readout_lanes.dart), so a kill's number,
          // its call-out and the badge can never print over each other or
          // climb out of the stage — at any stage height.
          final plan = _planReadout(
            context,
            Size(box.maxWidth, box.maxHeight),
            enemyId: enemyId,
            enemyH: enemyH,
            heroH: heroH,
            badgeLift: badgeLift,
          );
          // Experimental loop C0-01: the foe's dash ends on a strike mark
          // beside the delver. It used to travel a fixed 1.15x its own
          // width, which stopped it mid-floor, swinging at air. The row pins
          // both bodies to the stage ends, so the mark is measured: it leaves
          // [_foeStrikeGap] of floor between the two painted fronts. Reduce
          // Motion: no dash at all - the strike stays a lean in place.
          final heroW = _spriteWidth(_characterId, heroH);
          final foeW = _spriteWidth(enemyId, enemyH);
          final foeDepth = big ? 1.02 : 1.06;
          // Bosses and elites fill their frame. They strike at arm's length,
          // so the delver stays visible under the biggest hit in the game.
          final foeHalf = big ? 0.50 : _foeBodyHalf;
          final gap = math.max(
            0.0,
            box.maxWidth -
                heroW * (0.5 + _foeBodyHalf) -
                foeW * (0.5 + foeHalf * foeDepth) -
                _foeStrikeGap,
          );
          // A drawn strike reaches past the body, so the foe stops that much
          // sooner: the claw or the axe lands on the delver, not the shoulder.
          final foeReach = Motion.instance.reduced
              ? 0.0
              : foeDash(
                  gap: gap,
                  bodyFront: foeW * foeHalf * foeDepth,
                  strikeFront: _strikeFront(enemyId, enemyH) * foeDepth,
                );
          // The delver closes the same floor, stopping a weapon's length
          // short, so the edge and the damage number meet on the foe.
          final heroReach = Motion.instance.reduced
              ? null
              : math.max(0.0, gap - heroH * 0.16);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Dimensional stage v1: one static painter turns the empty
              // middle band into a shallow cavern diorama — far arch,
              // floor plane, fissures and foreground rock. No ticker, blur,
              // saveLayer or binary asset: idle combat keeps its two tiny
              // sprite-painter repaints/frame.
              // The painted place this fight happens in, edge to edge. The
              // painter above it only adds the crack, the sigil and the light
              // at the fighters' feet.
              Positioned(
                left: -Space.xl,
                right: -Space.xl,
                top: 0,
                bottom: 0,
                child: _StageArt(
                  Art.stageFor(
                    depth: widget.c.mapDepth,
                    boss: enemy['boss'] == true,
                    deep: widget.c.inDeep,
                  ),
                ),
              ),
              Positioned.fill(
                child: RepaintBoundary(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _CombatDioramaPainter(
                        painted: true,
                        cracked: enemy['boss'] == true &&
                            enemy['acts'] == null &&
                            (enemy['hp'] as int) * 2 <= (enemy['max_hp'] as int),
                        variant: enemyId.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) % 101),
                        boss: enemy['boss'] == true,
                        elite: enemy['elite'] == true,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: _Scenery(
                  room: Art.stageId(
                    depth: widget.c.mapDepth,
                    boss: enemy['boss'] == true,
                    deep: widget.c.inDeep,
                  ),
                  size: Size(box.maxWidth, box.maxHeight),
                  shakes: _roomShake,
                  onTouch: _touchScenery,
                ),
              ),
              if (_burstId > 0 && !Motion.instance.reduced)
                Positioned.fill(
                  child: IgnorePointer(
                    child: _Firebreak(
                      key: ValueKey(_burstId),
                      block: _burstBlock,
                      charge: _burstCharge,
                    ),
                  ),
                ),
              // Bodies in the Fight: what has been spilled so far this
              // encounter stays on the floor. C1-05: the stains are floor,
              // so they paint UNDER the combatants and their status chips
              // (they used to sit in the transient FX stack above them and
              // smear the burn chip's digits). Scoped to _fxTick like the
              // overlay it came from.
              Positioned.fill(
                child: RepaintBoundary(
                  child: IgnorePointer(
                    child: ValueListenableBuilder<int>(
                      valueListenable: _fxTick,
                      builder: (context, _, _) => _stains.isEmpty
                          ? const SizedBox.shrink()
                          : CustomPaint(
                              key: const ValueKey('stains'),
                              painter: FloorStainsPainter(
                                List.unmodifiable(_stains),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: Space.s),
                      // Scoped to _choreoTick: the swing rebuilds the delver,
                      // not the screen. RepaintBoundary keeps the lunge's
                      // transform from dirtying the rest of the stage.
                      child: RepaintBoundary(
                        // Also listens to the input tick (a die selection
                        // heats the weapon BEFORE the swing — the consumer
                        // used to miss it, critique 2026-09-10 §4) and the
                        // vitals tick (the body carries its HP).
                        child: ListenableBuilder(
                          listenable: _heroBand,
                          builder: (context, _) {
                            final player = _shownPlayer(
                              widget.c.state?['player'] as Map? ?? const {},
                            );
                            final condition = Condition.of(
                              (player['hp'] as int?) ?? 1,
                              (player['max_hp'] as int?) ?? 1,
                            );
                            final rig = CombatRig.forId(_characterId);
                            // C2-02: on the run-ending kill the delver rises
                            // and leans back — a 300 ms raised-weapon pose
                            // (a still lift under reduced motion).
                            final heroBlock = (player['block'] as int?) ?? 0;
                            final heroCharged = _weaponCharge >= 0.45;
                            final heroWidget = TweenAnimationBuilder<double>(
                              tween: Tween(end: _victoryBeat ? 1.0 : 0.0),
                              duration: Motion.instance.reduced
                                  ? Duration.zero
                                  : const Duration(milliseconds: 300),
                              curve: Curves.easeOutBack,
                              builder: (context, v, child) => Transform(
                                alignment: Alignment.bottomCenter,
                                transform: Matrix4.identity()
                                  ..translateByDouble(
                                    0,
                                    -VictoryBeat.poseLift * v,
                                    0,
                                    1,
                                  )
                                  ..rotateZ(-VictoryBeat.poseTilt * v),
                                child: child,
                              ),
                              child: _combatant(
                                sprite: rig != null
                                    ? CombatFigure(
                                        key: ValueKey('figure-$_characterId'),
                                        rig: rig,
                                        height: heroH,
                                        phase: _weaponPhase,
                                        plan: _playerPlan,
                                        charge: _weaponCharge,
                                        knock: _playerKnock,
                                        condition: condition,
                                        showWounds: BloodEffects.enabled.value,
                                        dye: Art.dyeFilter(
                                          widget.c.meta.dyeFor(_characterId),
                                        ),
                                        identity: identity,
                                      )
                                    : SpriteView(
                                        _characterId,
                                        key: ValueKey('hero-$_characterId'),
                                        height: heroH,
                                        bob:
                                            true, // LFP-4a: the stage always breathes
                                        // v0.27.0: the delver wears their dye into
                                        // the fight; enemies are never tinted.
                                        dye: Art.dyeFilter(
                                          widget.c.meta.dyeFor(_characterId),
                                        ),
                                        condition: condition,
                                        ichor: Ichor.blood,
                                        showWounds: BloodEffects.enabled.value,
                                      ),
                                spriteHeight: heroH,
                                spriteWidth: _spriteWidth(_characterId, heroH),
                                lungeToward: 1,
                                reach: heroReach,
                                lunge: _playerLunge,
                                knock: _playerKnock,
                                flash: _playerFlash,
                                dying: _playerDying,
                                squash: _playerSquash,
                                braced: _playerBraced,
                                condition: condition,
                                plan: _playerPlan,
                                articulated: rig != null,
                                // C0-05: white beat, then a red hurt tint;
                                // an 8 px jolt back with a one-frame squash.
                                hurt: _playerHurt,
                                jolt: _playerJolt,
                                knockDp: 8.0,
                                hand: SpriteMeta.cachedOrNull
                                    ?.sheet(_characterId)
                                    ?.hand,
                                // The delver's signature weapon: idles in the
                                // hand socket, coils on the wind-up, swings
                                // with the lunge, braces across the body on
                                // guard.
                                weapon: rig != null
                                    ? null
                                    : WeaponView(
                                        _characterId,
                                        // Keep state across pool evolution; changing
                                        // the build should morph the existing weapon,
                                        // not restart its choreography controller.
                                        key: const ValueKey('combat-weapon'),
                                        height: heroH,
                                        phase: _weaponPhase,
                                        // Die -> weapon causality made visible: the
                                        // selected die's pips heat the blade before
                                        // the swing.
                                        charge: _weaponCharge,
                                        // The weapon's edge/profile now reflects the
                                        // pool forged so far (presentation only).
                                        identity: identity,
                                        plan: _playerPlan,
                                      ),
                              ),
                            );
                            if (heroBlock <= 0 && !heroCharged) {
                              return heroWidget;
                            }
                            return Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.bottomCenter,
                              children: [
                                if (heroCharged)
                                  Positioned(
                                    bottom: -8,
                                    child: IgnorePointer(
                                      child: Container(
                                        key: const ValueKey('hero-charge-halo'),
                                        width: heroH * 1.05,
                                        height: heroH * 0.26,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.all(
                                            Radius.elliptical(heroH, 26),
                                          ),
                                          gradient: RadialGradient(
                                            colors: [
                                              EmberColors.ember.withValues(
                                                alpha: 0.34 * _weaponCharge,
                                              ),
                                              EmberColors.ember.withValues(
                                                alpha: 0.0,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                heroWidget,
                                if (heroBlock > 0)
                                  Positioned(
                                    right: -14,
                                    bottom: 2,
                                    width: heroH * 0.42,
                                    height: heroH * 0.88,
                                    child: IgnorePointer(
                                      child: CustomPaint(
                                        key: const ValueKey('hero-ward-arc'),
                                        painter: _HeroWardArcPainter(
                                          strength: (heroBlock / 12.0).clamp(
                                            0.35,
                                            1.0,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: Space.s),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.topCenter,
                        children: [
                          // Scoped to _choreoTick (see the delver above).
                          RepaintBoundary(
                            child: ListenableBuilder(
                              listenable: _foeBand,
                              builder: (context, _) {
                                final live = _shownEnemy ?? enemy;
                                final condition = Condition.of(
                                  (live['hp'] as int?) ?? 1,
                                  (live['max_hp'] as int?) ?? 1,
                                );
                                // Ashfall (2026-09-24): the slain foe
                                // crumbles into its own art pixels inside
                                // the unchanged death beat. Reduce motion,
                                // or a sheet not yet decoded, keeps the
                                // legacy fade-and-sink below.
                                final ashfall =
                                    _enemyDying &&
                                    !Motion.instance.reduced &&
                                    SpriteAshfall.ready(enemyId);
                                final foeWidget = _combatant(
                                  sprite: ashfall
                                      ? SpriteAshfall(
                                          enemyId,
                                          key: ValueKey('ashfall-$enemyId'),
                                          height: enemyH,
                                          flipX: true,
                                          // The blow came from the delver's
                                          // side: ash drifts away from it.
                                          away: 1,
                                          duration:
                                              _CombatScreenState._deathTime,
                                        )
                                      : TweenAnimationBuilder<double>(
                                          // Wind-up heat: the telegraph
                                          // warms the body's own pixels
                                          // (the sprite paint's srcATop
                                          // filter), never the stage
                                          // around it. Same timing as the
                                          // old box tint.
                                          tween: Tween<double>(
                                            end: _enemySquash ? 1.0 : 0.0,
                                          ),
                                          duration: _CombatScreenState._pace(
                                            _enemyPlan.windupMs,
                                          ),
                                          builder: (context, heat, _) => SpriteView(
                                            enemyId,
                                            key: ValueKey('enemy-$enemyId'),
                                            height: enemyH,
                                            flipX: true,
                                            // Charging foes (2026-09-24): the
                                            // lunge plays the sheet's authored
                                            // run cycle, so legs and wings drive
                                            // the strike instead of an idle
                                            // pose sliding across the stage.
                                            // No run row -> idle (SpriteView).
                                            // C0-01: the legs stop when the
                                            // blow lands on the mark.
                                            state: _enemyLunge && !_enemyStruck
                                                ? 'run'
                                                : 'idle',
                                            fps: _enemyLunge && !_enemyStruck
                                                ? 14
                                                : null,
                                            strikes: true,
                                            // Wind-up while it coils and for
                                            // half the dash, then the blow.
                                            strikeFrame: _enemySwing
                                                ? 1
                                                : _enemySquash || _enemyLunge
                                                ? 0
                                                : null,
                                            // Living idles: wisps hover off
                                            // their shadow, brutes heave,
                                            // crawlers scuttle.
                                            idle: enemyIdleFor(
                                              enemyId,
                                              boss: enemy['boss'] == true,
                                              elite: enemy['elite'] == true,
                                            ),
                                            bob: true, // LFP-4a
                                            // LFP-4b: slow lean while an attack is
                                            // telegraphed — the badge gets body
                                            // language.
                                            sway:
                                                intent['kind'] == 'attack' ||
                                                intent['kind'] ==
                                                    'attack_block' ||
                                                // v0.47.0: a wind-up has body language.
                                                intent['kind'] == 'charge',
                                            condition: condition,
                                            ichor: ichorFor(enemyId),
                                            showWounds:
                                                BloodEffects.enabled.value,
                                            dye: heat <= 0.001
                                                ? null
                                                : ColorFilter.mode(
                                                    _windupHeat.withValues(
                                                      alpha:
                                                          _windupHeat.a * heat,
                                                    ),
                                                    BlendMode.srcATop,
                                                  ),
                                          ),
                                        ),
                                  spriteHeight: enemyH,
                                  spriteWidth: _spriteWidth(enemyId, enemyH),
                                  // Slight depth scale: the enemy stands a
                                  // step closer.
                                  depthScale: big ? 1.02 : 1.06,
                                  lungeToward: -1,
                                  lunge: _enemyLunge,
                                  knock: _enemyKnock,
                                  flash: _enemyFlash,
                                  hurt: _enemyHurt,
                                  ember: _enemyEmber,
                                  // C4-02: a boss slain under reduced
                                  // motion drains to grey from the blow.
                                  drain: _enemyDrain,
                                  dying: _enemyDying,
                                  squash: _enemySquash,
                                  braced: _enemyBraced,
                                  condition: condition,
                                  enemyPlan: _enemyPlan,
                                  windup: true,
                                  dissolve: ashfall,
                                  reach: foeReach,
                                  struck: _enemyStruck,
                                  jolt: _enemyJolt,
                                  recover: _CombatScreenState._pace(200),
                                );
                                if (!big || _enemyDying) return foeWidget;
                                final isBoss = enemy['boss'] == true;
                                return Stack(
                                  clipBehavior: Clip.none,
                                  alignment: Alignment.bottomCenter,
                                  children: [
                                    Positioned(
                                      bottom: -10,
                                      child: IgnorePointer(
                                        child: Container(
                                          key: const ValueKey(
                                            'boss-menace-halo',
                                          ),
                                          width: enemyH * 1.12,
                                          height: enemyH * 0.24,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.all(
                                              Radius.elliptical(enemyH, 28),
                                            ),
                                            border: Border.all(
                                              color:
                                                  (isBoss
                                                          ? EmberColors.kindBoss
                                                          : EmberColors
                                                                .kindElite)
                                                      .withValues(alpha: 0.42),
                                              width: 1.4,
                                            ),
                                            gradient: RadialGradient(
                                              colors: [
                                                (isBoss
                                                        ? EmberColors.kindBoss
                                                        : EmberColors.kindElite)
                                                    .withValues(
                                                      alpha: isBoss
                                                          ? 0.28
                                                          : 0.18,
                                                    ),
                                                Colors.transparent,
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    foeWidget,
                                  ],
                                );
                              },
                            ),
                          ),
                          // Intent as an icon badge floating above the enemy
                          // (overlaid, so it never adds layout height). The lift
                          // is clamped so the badge never escapes the stage upward.
                          //
                          // LFP-3a: the badge owns this slot ALONE. Burn stacks
                          // used to share its row — "🛡13 🔥3" read as one intent
                          // ("it will shield 13 and burn me for 3"), misread live
                          // in the plan playtest. Status now renders on the body
                          // below, in a visibly different chip style.
                          Positioned(
                            top: -badgeLift,
                            // v0.47.0 plate critique: the badge used to center
                            // on the enemy box (sprite width), so any 2-chip
                            // badge (attack_block, charge) escaped the screen's
                            // right edge on 320px @1.3x text. Anchoring its
                            // RIGHT edge Space.s inside the screen (the stack
                            // sits Space.xl from it) keeps every width legible;
                            // at 360px this lands within a few px of the old
                            // centered position.
                            right: -(Space.xl - Space.s),
                            // C0-03: a foe at 0 HP has no next move — the
                            // badge fades the moment the lethal blow lands
                            // (contact-timed HP), instead of lingering over
                            // the kill's readout.
                            child: ListenableBuilder(
                              listenable: _foeBand,
                              builder: (context, child) {
                                final live = _shownEnemy ?? enemy;
                                final dead =
                                    _enemyDying ||
                                    ((live['hp'] as int?) ?? 1) <= 0;
                                return IgnorePointer(
                                  ignoring: dead,
                                  child: AnimatedOpacity(
                                    opacity: dead ? 0 : 1,
                                    duration: Motion.instance.reduced
                                        ? Duration.zero
                                        : const Duration(milliseconds: 140),
                                    child: child,
                                  ),
                                );
                              },
                              child: KeyedSubtree(
                                key: TourAnchors.of(TourBeats.intent),
                                child: ListenableBuilder(
                                  listenable: _vitalsBand,
                                  builder: (context, _) {
                                    final pMap = _shownPlayer(
                                      widget.c.state?['player'] as Map? ??
                                          const {},
                                    );
                                    final pBlock =
                                        (pMap['block'] as num?)?.toInt() ?? 0;
                                    return _IntentBadge(
                                      intent,
                                      playerBlock: pBlock,
                                      onLongPress: () => _explainIntent(intent),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                          // LFP-3a: status stacks live ON the enemy sprite —
                          // what it is suffering, not what it will do. Small
                          // sprite-hugging pill, deliberately unlike the
                          // squared intent badge.
                          //
                          // C1-05: a slain foe is not burning any more — the
                          // chip leaves with the intent badge (same dead flag,
                          // same 140 ms fade, instant under Reduce Motion)
                          // instead of riding the dissolve into the summary.
                          if ((enemy['burn'] as int? ?? 0) > 0)
                            Positioned(
                              bottom: -4,
                              right: -14,
                              child: ListenableBuilder(
                                listenable: _foeBand,
                                builder: (context, child) {
                                  final live = _shownEnemy ?? enemy;
                                  final dead =
                                      _enemyDying ||
                                      ((live['hp'] as int?) ?? 1) <= 0;
                                  return IgnorePointer(
                                    ignoring: dead,
                                    child: AnimatedOpacity(
                                      opacity: dead ? 0 : 1,
                                      duration: Motion.instance.reduced
                                          ? Duration.zero
                                          : const Duration(milliseconds: 140),
                                      child: child,
                                    ),
                                  );
                                },
                                child: _StatusChip(
                                  icon: Icons.local_fire_department,
                                  color: EmberColors.ember,
                                  value: enemy['burn'] as int,
                                  semantics:
                                      'Burning, ${enemy['burn']} stacks. Long press to explain.',
                                  onLongPress: () =>
                                      _explainBurn(enemy['burn'] as int),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // v0.188.0 ELI5 First-Run Guided Coach: zero-layout-height floating
              // pill at the top of the stage so first-time players (runsPlayed == 0)
              // get crystal-clear 1-step-at-a-time plain-English coaching with 0px
              // column height impact at any screen size or text scale.
              if (widget.c.meta.runsPlayed == 0 &&
                  !big &&
                  (widget.c.sim?.run?['fights_won'] ?? 0) == 0)
                Positioned(
                  top: 4,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: ListenableBuilder(
                        listenable: Listenable.merge([
                          _diceBand,
                          widget.c,
                          _fxTick,
                        ]),
                        builder: (context, _) {
                          final live = _hud(context);
                          if (live == null ||
                              // The guided cards already say this.
                              widget.c.tour.running ||
                              _rerollMode ||
                              MediaQuery.sizeOf(context).height < 600 ||
                              _notes.any((n) => n.lane == _NoteLane.stage) ||
                              _help != null ||
                              _victoryBeat ||
                              _bossKillFlash ||
                              _pops.isNotEmpty) {
                            return const SizedBox.shrink();
                          }
                          final rolled = live.rolled;
                          final unassigned = rolled == null
                              ? 0
                              : [
                                  for (var i = 1; i <= live.dice0.length; i++)
                                    if (live.assigned['$i'] == null) i,
                                ].length;
                          final String coachLine;
                          final IconData coachIcon;
                          if (rolled == null) {
                            coachLine =
                                'Step 1: Tap ROLL to throw your dice!';
                            coachIcon = Icons.casino;
                          } else if (unassigned == 0) {
                            coachLine =
                                'Step 4: All dice used! Tap END TURN.';
                            coachIcon = Icons.check_circle_outline;
                          } else if (selected == null) {
                            coachLine =
                                'Step 2: Tap a bright die to pick it!';
                            coachIcon = Icons.touch_app;
                          } else {
                            coachLine =
                                'Step 3: Tap ATTACK or BLOCK below!';
                            coachIcon = Icons.bolt;
                          }
                          return Center(
                            child: Container(
                              key: const ValueKey('eli5-coach-banner'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: Space.m,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: EmberColors.raised.withValues(
                                  alpha: 0.94,
                                ),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: EmberColors.gold.withValues(
                                    alpha: 0.78,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    coachIcon,
                                    size: 13,
                                    color: EmberColors.gold,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      coachLine,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: EmberText.micro.copyWith(
                                        color: EmberColors.textPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              // LFP-2a: assignment preview — floats at the stage floor
              // between the combatants (no layout height, no button-label
              // change, so the play harness and height budgets are safe).
              Positioned(
                left: 0,
                right: 0,
                bottom: Space.s,
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: ValueListenableBuilder<int>(
                      valueListenable: _uiTick,
                      builder: (context, _, _) {
                        final text = preview();
                        if (text == null || text.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.m,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: EmberColors.raised.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: EmberColors.line),
                            ),
                            child: FittedBox(fit: BoxFit.scaleDown, child: Text(
                              text,
                              style: EmberText.micro.copyWith(
                                color: EmberColors.textPrimary,
                                letterSpacing: 0.5,
                              ),
                            )),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              // Transient overlay layers, scoped to _fxTick: a damage pop
              // or a call-out spawning/expiring rebuilds THIS stack only —
              // it used to setState the whole 1000-line screen build.
              Positioned.fill(
                child: RepaintBoundary(
                  child: ValueListenableBuilder<int>(
                    valueListenable: _fxTick,
                    builder: (context, _, _) => Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // C1-01 boss kill: a warm bloom from the boss,
                        // clipped to the stage and capped so the dissolve
                        // stays visible (a dim tint under reduced motion).
                        Positioned.fill(
                          key: const ValueKey('boss-kill-flash'),
                          child: ClipRect(
                            child: BossKillFlash(
                              on: _bossKillFlash,
                              reduced: Motion.instance.reduced,
                              focus: plan.geometry.enemyBody.center,
                              stage: plan.geometry.stage,
                            ),
                          ),
                        ),
                        // C2-02: the run-ending kill's victory beat —
                        // banner + rising embers, scoped to the stage.
                        // C4-01: the banner is placed clear of the delver's
                        // victory pose (and of the boss while there's room).
                        if (_victoryBeat)
                          Positioned.fill(
                            key: const ValueKey('victory-beat'),
                            child: ClipRect(
                              child: VictoryBeat(
                                source: plan.geometry.enemyBody,
                                hero: VictoryBeat.heroEnvelope(
                                  floorY: box.maxHeight - Space.s,
                                  heroH: heroH,
                                ),
                                reduced: Motion.instance.reduced,
                              ),
                            ),
                          ),
                        // Stage-lane call-outs (burn ticks, exact-kill,
                        // overkill — and dice call-outs when the tray lane
                        // is busy), each in its planned slot above the
                        // actors' heads at >= 12 sp (C0-03 + C1-02). A slot
                        // that vanished under a note (ROLL shrinks the
                        // stage) simply stops drawing it.
                        for (final n in _notes.where(
                          (n) => n.lane == _NoteLane.stage,
                        ))
                          if (plan.placeNote(
                                n.slot,
                                _noteSize(
                                  n.text,
                                  icon: n.icon != null,
                                  fontSize: _enemyNoteSize,
                                ),
                              )
                              case final at?)
                            _placed(
                              at,
                              (p) => _victoryClear(
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: TextPop(
                                    key: ValueKey('note-${n.id}'),
                                    text: n.text,
                                    color: n.color,
                                    icon: n.icon,
                                    fontSize: _enemyNoteSize,
                                    duration: n.life,
                                    rise: p.rise,
                                    overshoot: p.overshoot,
                                    onDone: () => _fxUpdate(() => _retire(n)),
                                  ),
                                ),
                              ),
                              key: ValueKey('note-slot-${n.id}'),
                              fitted: true,
                            ),
                        // C1-02: a long-press / spoken explanation — help,
                        // not a combat read — on an opaque pill that wraps,
                        // so it never shrinks below 12 sp to fit one line.
                        if (_help case final help?)
                          Positioned(
                            key: ValueKey('help-slot-${help.id}'),
                            left: Space.s,
                            // Leave the intent visible while explaining it.
                            // On a stage too short for three wrapped lines
                            // beside the badge, the words win: the pill takes
                            // the full width instead of cutting off.
                            right: box.maxHeight < 150
                                ? Space.s
                                : math.min(
                                    box.maxWidth * .46,
                                    math.max(128.0, _badgeSeen.width) +
                                        Space.s,
                                  ),
                            top: Space.xs,
                            child: IgnorePointer(
                              child: _victoryClear(
                                HelpPill(
                                  key: ValueKey('help-${help.id}'),
                                  text: help.text,
                                  color: help.color,
                                  icon: help.icon,
                                  duration: help.life,
                                  onDone: () => _fxUpdate(() {
                                    if (identical(_help, help)) _help = null;
                                  }),
                                ),
                              ),
                            ),
                          ),
                        // Contact FX: weapon smear / claw rake / guard arc over the victim.
                        // Keyed at the Stack level: inserting a call-out or
                        // number before a slash must not re-match it by
                        // index and restart its animation (C0-03 finding).
                        for (final fx in _fx)
                          Positioned(
                            key: ValueKey('fx-slot-${fx.id}'),
                            left: fx.onPlayer ? 0 : null,
                            right: fx.onPlayer ? null : 0,
                            bottom: Space.s,
                            width: (fx.onPlayer ? heroH : enemyH) * 1.35,
                            height: (fx.onPlayer ? heroH : enemyH) * 1.35,
                            child: switch (fx.kind) {
                              _FxKind.guard => GuardFlash(
                                key: ValueKey('fx-${fx.id}'),
                                facing: fx.onPlayer ? 1 : -1,
                                onDone: () {
                                  _fxUpdate(() => _fx.remove(fx));
                                },
                              ),
                              _FxKind.dust => FloorDust(
                                key: ValueKey('fx-${fx.id}'),
                                onDone: () {
                                  _fxUpdate(() => _fx.remove(fx));
                                },
                              ),
                              _FxKind.blood => BloodBurst(
                                key: ValueKey('fx-${fx.id}'),
                                severity: fx.severity,
                                // Droplets fly AWAY from the attacker.
                                facing: fx.onPlayer ? -1 : 1,
                                ichor: fx.ichor,
                                seed: fx.seed,
                                onStains: (landed) =>
                                    _keepStains(landed, onPlayer: fx.onPlayer),
                                onDone: () {
                                  _fxUpdate(() => _fx.remove(fx));
                                },
                              ),
                              _FxKind.cleanCut => CleanCutFlash(
                                key: ValueKey('fx-${fx.id}'),
                                color: fx.color,
                                onDone: () {
                                  _fxUpdate(() => _fx.remove(fx));
                                },
                              ),
                              _ => Stack(
                                fit: StackFit.expand,
                                clipBehavior: Clip.none,
                                children: [
                                  ImpactShockwave(
                                    key: ValueKey('shock-${fx.id}'),
                                    color: fx.color,
                                    facing: fx.onPlayer ? -1 : 1,
                                  ),
                                  ImpactSlash(
                                    key: ValueKey('fx-${fx.id}'),
                                    claws: fx.kind == _FxKind.claws,
                                // C0-05: the rake on the delver is gone
                                // within ~130 ms instead of hanging through
                                // the whole hit reaction.
                                // C0-13: a blade's contact nick on the foe
                                // is a flash (<=120 ms) — the trail itself
                                // rides the blade now.
                                duration:
                                    fx.onPlayer && fx.kind == _FxKind.claws
                                    ? const Duration(milliseconds: 130)
                                    : !fx.onPlayer &&
                                          fx.kind == _FxKind.slash &&
                                          (fx.shape ?? ContactShape.cut) ==
                                              ContactShape.cut
                                    ? const Duration(milliseconds: 120)
                                    : const Duration(milliseconds: 340),
                                shape: fx.shape,
                                facing: fx.onPlayer ? -1 : 1,
                                color: fx.color,
                                    onDone: () {
                                      _fxUpdate(() => _fx.remove(fx));
                                    },
                                  ),
                                ],
                              ),
                            },
                          ),
                        // Floating damage numbers over the body that took
                        // the hit, in planned zones (C0-03).
                        for (final p in _pops)
                          _placed(
                            () {
                              final size = _popSize(
                                context,
                                p.amount,
                                blocked: p.blocked,
                              );
                              return p.onPlayer
                                  ? plan.placeHeroPop(size, lane: p.lane)
                                  : plan.placeEnemyPop(size, lane: p.lane);
                            }(),
                            key: ValueKey('pop-slot-${p.id}'),
                            (at) => _victoryClear(
                              DamagePop(
                                key: ValueKey('pop-${p.id}'),
                                amount: p.amount,
                                blocked: p.blocked,
                                onPlayer: p.onPlayer,
                                rise: at.rise,
                                drift: at.drift,
                                onDone: () {
                                  _fxUpdate(() => _pops.remove(p));
                                },
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static const double _enemyNoteSize = _CombatScreenState._stageNoteSize;

  /// A readout piece at its planned resting box (stage coordinates).
  /// Call-outs are fitted INTO the box (it may be a scaled-down band slot);
  /// numbers size themselves (the box is their measured natural size), so
  /// they overflow it rather than ever wrapping.
  Widget _placed(
    ReadoutPlacement at,
    Widget Function(ReadoutPlacement at) child, {
    required Key key,
    bool fitted = false,
  }) => Positioned(
    key: key,
    left: at.box.left,
    top: at.box.top,
    width: at.box.width,
    height: at.box.height,
    child: fitted
        ? child(at)
        : OverflowBox(
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            child: child(at),
          ),
  );

  Size _popSize(BuildContext context, int amount, {required bool blocked}) {
    final tp = TextPainter(
      text: TextSpan(
        text: blocked ? 'BLOCKED' : '-$amount',
        style: DamagePop.styleFor(blocked: blocked),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final size = tp.size;
    tp.dispose();
    return size;
  }

  /// Stage geometry → readout plan (memoised per geometry in ReadoutLanes).
  ReadoutPlan _planReadout(
    BuildContext context,
    Size stage, {
    required String enemyId,
    required double enemyH,
    required double heroH,
    required double badgeLift,
  }) {
    final spriteW = _spriteWidth(enemyId, enemyH);
    final enemyBody = Rect.fromLTWH(
      stage.width - spriteW,
      stage.height - Space.s - enemyH,
      spriteW,
      enemyH,
    );
    final heroBody = Rect.fromLTWH(
      0,
      stage.height - Space.s - heroH,
      heroH * 0.62,
      heroH,
    );
    // Reserve the largest badge laid out so far in this fight (measured
    // after layout — size can't be read during build), or a two-chip badge
    // at the current text scale before the first frame. It only ever grows,
    // so a narrower next intent never shuffles the plan.
    final k = MediaQuery.textScalerOf(context).scale(14) / 14;
    final badgeSize = _badgeSeen == Size.zero
        ? Size(112 * k, 40 * k)
        : _badgeSeen;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = TourAnchors.of(TourBeats.intent).currentContext;
      final ro = ctx?.findRenderObject();
      if (ro is RenderBox && ro.hasSize) {
        final sz = ro.size;
        if (sz.width > _badgeSeen.width || sz.height > _badgeSeen.height) {
          _badgeSeen = Size(
            math.max(sz.width, _badgeSeen.width),
            math.max(sz.height, _badgeSeen.height),
          );
        }
      }
    });
    final badgeRight = stage.width + (Space.xl - Space.s);
    final badge = Rect.fromLTWH(
      badgeRight - badgeSize.width,
      stage.height - Space.s - enemyH - badgeLift,
      badgeSize.width,
      badgeSize.height,
    );
    final scaler = MediaQuery.textScalerOf(context);
    _noteScaler = scaler;
    final longNote = TextPop.measure(
      'OVERKILL +3 → NEXT FOE',
      fontSize: _enemyNoteSize,
      hasIcon: true,
      textScaler: scaler,
    );
    final plan = ReadoutLanes.plan(
      StageGeometry(
        stage: stage,
        enemyBody: enemyBody,
        heroBody: heroBody,
        badge: badge,
      ),
      // The widest likely number: a two-digit hit or the BLOCKED stamp.
      typicalPop: () {
        final hit = _popSize(context, 88, blocked: false);
        final stamp = _popSize(context, 0, blocked: true);
        return Size(
          math.max(hit.width, stamp.width),
          math.max(hit.height, stamp.height),
        );
      }(),
      noteHeight: longNote.height,
      typicalNoteWidth: longNote.width,
      minNoteScale: ReadoutLanes.minNoteSp / _enemyNoteSize,
    );
    _readoutPlan = plan;
    return plan;
  }

  /// Listenables for the two bodies (cached per state; see _wireBands).
  Listenable get _heroBand => _heroBandCache ??= Listenable.merge([
    _choreoTick,
    _contactTick,
    _uiTick,
    widget.c.playerVitalsTick,
    BloodEffects.enabled,
  ]);
  Listenable get _foeBand => _foeBandCache ??= Listenable.merge([
    _choreoTick,
    _contactTick,
    widget.c.enemyTick,
    BloodEffects.enabled,
  ]);

  /// Sprite width for [id] at [height] from the sheet's frame aspect (the
  /// SpriteView lays itself out the same way). Falls back to square.
  /// How far the drawn strike reaches past the middle of the body, or 0.
  double _strikeFront(String id, double height) {
    final def = SpriteMeta.cachedOrNull?.sheet(id);
    final front = def?.strike?.front ?? 0;
    return def == null ? 0 : front * height * def.pixelScale / def.frameH;
  }

  double _spriteWidth(String id, double height) {
    final def = SpriteMeta.cachedOrNull?.sheet(id);
    if (def == null) return height;
    return height * def.frameW / def.frameH;
  }

  Widget _combatant({
    required Widget sprite,
    required double spriteHeight,
    required int lungeToward, // +1 lunges right, -1 lunges left
    required bool lunge,
    required bool knock,
    required bool flash,
    required bool dying,
    required bool squash,
    // Wind-up telegraph (enemy only): lean away + darken during the squash
    // so the incoming strike reads in the body, not just the intent badge.
    bool windup = false,
    double depthScale = 1.0,
    double? spriteWidth,
    Widget? weapon,
    // v0.183.0 Bodies in the Fight ------------------------------------
    /// Guard stance while block is up.
    bool braced = false,

    /// How hurt: slump, sag, pallor (breathing/wounds live in the sprite).
    Condition condition = Condition.fresh,

    /// The hero's authored strike (timings + body amplitudes).
    StrikePlan? plan,

    /// The enemy's body-type strike.
    EnemyStrikePlan? enemyPlan,

    /// Forward-hand socket on the idle frame (frame fractions), if known.
    Offset? hand,

    /// Joint rig owns anatomy/weight shift; do not also squash the whole
    /// sprite matrix. Stage translation and terminal treatment stay shared.
    bool articulated = false,

    /// Ashfall owns this death: [sprite] crumbles in place, so the legacy
    /// fade/sink and the pallor drain (which would grey the heat glow) are
    /// skipped. Shadow fade and the ember burst still play.
    bool dissolve = false,

    /// Experimental loop C0-01: how far the lunge carries the body, in
    /// logical px (the stage measures the gap to a strike mark beside the
    /// opponent). Null keeps the legacy advance x body width.
    double? reach,

    /// C0-01: the lunge has landed - a hop comes down onto the mark.
    bool struck = false,

    /// C0-01/C0-05: contact squash, applied instantly (never tweened) for
    /// the frame or two it is set.
    bool jolt = false,

    /// C0-05: the red hurt tint that follows the white contact flash.
    bool hurt = false,

    /// C4-02: ember-hot body after a boss's killing blow (crossfades from
    /// the white beat over 160 ms; the dissolve inherits it).
    bool ember = false,

    /// C4-02: colour drain to grey over ~300 ms (reduced-motion boss
    /// death), starting from the body's current pallor.
    bool drain = false,

    /// C0-05: knockback in logical px, snapped in fast (null keeps the
    /// legacy 22%-of-width slide).
    double? knockDp,

    /// C0-01: how long the body eases back to its mark after a lunge (null
    /// keeps the legacy knock time).
    Duration? recover,
  }) {
    Widget w = sprite;
    final dir = lungeToward.toDouble();
    final width = spriteWidth ?? spriteHeight;
    // Pallor: the colour drains as the body is hurt. Only wraps when there
    // is something to show, so a fresh sprite renders pixel-identical.
    if (drain && !dissolve) {
      final from = condition.pallor;
      w = TweenAnimationBuilder<double>(
        tween: Tween(begin: from, end: 1.0),
        duration: _CombatScreenState._pace(300),
        curve: Curves.easeOut,
        child: w,
        builder: (context, amount, child) => ColorFiltered(
          colorFilter: ColorFilter.matrix(pallorMatrix(amount)),
          child: child,
        ),
      );
    } else if (condition.pallor > 0.01 && !dissolve) {
      w = ColorFiltered(
        colorFilter: ColorFilter.matrix(pallorMatrix(condition.pallor)),
        child: w,
      );
    }
    // Weapon grip: pinned to the sheet's forward-hand socket (the widget's
    // grip point is at 0.5 w / 0.66 h of its own square box). Without a
    // socket, the legacy roster offset.
    Widget? heldWeapon;
    if (weapon != null) {
      final gripDx = hand == null
          ? spriteHeight * 0.30
          : (hand.dx - 0.5) * width;
      final gripBottom = hand == null
          ? spriteHeight * 0.02 + spriteHeight * 0.34
          : (1.0 - hand.dy) * spriteHeight;
      heldWeapon = Positioned(
        bottom: gripBottom - spriteHeight * 0.34,
        child: Transform.translate(offset: Offset(gripDx, 0), child: weapon),
      );
    }
    if (heldWeapon != null) {
      w = Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [w, heldWeapon],
      );
    }
    // Hit-flash on the body and its weapon only: the shadow under them is
    // floor, and it used to turn into a white disc.
    final lit = AnimatedSwitcher(
      duration: Duration(milliseconds: ember ? 160 : 60),
      child: flash
          ? ColorFiltered(
              key: const ValueKey('flash'),
              // Bright, not blank: the body keeps its shape under the hit.
              colorFilter: const ColorFilter.mode(
                Color(0xCCFFFFFF),
                BlendMode.srcATop,
              ),
              child: w,
            )
          // C0-05: after one white beat the hurt body burns red, so the hit
          // reads as pain instead of a frozen white cut-out.
          : ember
          ? ColorFiltered(
              key: const ValueKey('ember'),
              colorFilter: ColorFilter.mode(
                EmberColors.ember.withValues(alpha: 0.62),
                BlendMode.srcATop,
              ),
              child: w,
            )
          : hurt
          ? ColorFiltered(
              key: const ValueKey('hurt'),
              colorFilter: ColorFilter.mode(
                EmberColors.danger.withValues(alpha: 0.55),
                BlendMode.srcATop,
              ),
              child: w,
            )
          : KeyedSubtree(key: const ValueKey('plain'), child: w),
    );
    // Grounding: soft shadow ellipse under the feet (+ ember dissolve cloud
    // while dying). The weapon sits inside this stack so it inherits every
    // transform — squash, lunge, hit-flash, death fade — with its grip
    // riding at the sprite's hand.
    w = Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        Positioned(
          bottom: -4,
          child: AnimatedOpacity(
            duration: _CombatScreenState._deathTime,
            opacity: dying ? 0.0 : 1.0,
            child: Container(
              width: spriteHeight * 0.82,
              height: spriteHeight * 0.16,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.all(
                  Radius.elliptical(spriteHeight, 20),
                ),
                // Crisp concentric ellipses fake a soft
                // contact shadow without MaskFilter.blur.
                border: Border.all(
                  color: const Color(0xFFEF7B23).withValues(alpha: 0.12),
                  width: 1.0,
                ),
                color: Colors.black.withValues(alpha: 0.46),
              ),
            ),
          ),
        ),
        lit,
        if (dying)
          Positioned.fill(
            child: EmberBurst(
              duration: _CombatScreenState._deathTime,
              count: 30,
            ),
          ),
      ],
    );
    // The delver's death is a fall, not a fade: over backwards, one bounce.
    if (lungeToward > 0 && dying && !Motion.instance.reduced) {
      w = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: _CombatScreenState._pace(460),
        curve: Curves.bounceOut,
        child: w,
        builder: (_, v, child) => Transform.rotate(
          angle: -1.42 * v,
          alignment: const Alignment(-.1, .94),
          child: child,
        ),
      );
    }
    // Death: fade out while sinking (collapse) into the ember cloud.
    w = AnimatedOpacity(
      opacity: dying && !dissolve ? 0.0 : 1.0,
      duration: _CombatScreenState._deathTime,
      // The delver lies where they fell before the dark takes them.
      curve: lungeToward > 0
          ? const Interval(.72, 1, curve: Curves.easeIn)
          : Curves.easeIn,
      child: AnimatedSlide(
        offset: dying && !dissolve
            ? (lungeToward > 0 ? const Offset(-.12, 0) : const Offset(0, 0.35))
            : Offset.zero,
        duration: _CombatScreenState._deathTime,
        curve: Curves.easeIn,
        child: w,
      ),
    );
    // Wind-up tint: threat reads as a heat shift on the body. Since
    // 2026-09-24 it is painted by the foe's own sprite (see the enemy
    // SpriteView's windup heat above): the old foregroundDecoration blended
    // srcATop over the whole box, stage background included, so every
    // enemy wind-up showed a translucent red rectangle around the foe.
    // ------------------------------------------------------------------
    // The body. One matrix about the feet: lean (rotation), crouch or
    // stretch (scale), lift (hop). Which pose applies is decided by the
    // same flags the choreography always used; how FAR it goes comes from
    // the strike plan and the body's condition.
    final pose = _bodyPose(
      dir: dir,
      squash: squash,
      lunge: lunge,
      knock: knock,
      braced: braced,
      condition: condition,
      plan: plan,
      enemyPlan: enemyPlan,
      windup: windup,
      struck: struck,
    );
    final m = Matrix4.identity();
    if (!articulated) {
      m
        ..translateByDouble(pose.dx, -pose.lift * spriteHeight, 0.0, 1.0)
        ..rotateZ(pose.lean)
        ..scaleByDouble(pose.scaleX, pose.scaleY, pose.scaleX, 1.0);
    }
    // C0-01/C0-05: the contact squash rides the depth scale, so toggling it
    // never changes the tree (no state or animation restarts).
    w = Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.diagonal3Values(
        depthScale * (jolt ? 1.08 : 1.0),
        depthScale * (jolt ? 0.90 : 1.0),
        1.0,
      ),
      child: AnimatedContainer(
        duration: pose.duration,
        curve: pose.curve,
        transformAlignment: Alignment.bottomCenter,
        transform: m,
        child: w,
      ),
    );
    // Lunge toward the opponent / knockback away from them. The stab
    // travels furthest, the maul barely leaves its feet (plan.advance).
    // Jointed bodies keep their weight over the feet: translate less than
    // the old whole-sprite launch, with the distinct cut/maul advances intact.
    final advance = lunge
        ? (plan?.advance ?? enemyPlan?.advance ?? 1.0) *
              (articulated ? 0.72 : 1.0)
        : 0.0;
    // C0-01: a measured reach becomes the slide's width fraction (the
    // slide's child is exactly the body's box). C0-05: a knockback given in
    // px snaps in over ~60 ms instead of sliding for 140.
    final dx = lunge
        ? (reach != null ? reach / width : 1.15 * advance) * lungeToward
        : knock
        ? (knockDp != null ? -knockDp / width : -0.22) * lungeToward
        : braced
        ? -0.03 * lungeToward
        : 0.0;
    return AnimatedSlide(
      offset: Offset(dx, 0),
      duration: lunge
          ? _CombatScreenState._pace(
              plan?.travelMs ?? enemyPlan?.travelMs ?? 250,
            )
          : knock
          ? (knockDp != null
                ? _CombatScreenState._pace(60)
                : _CombatScreenState._knockTime)
          : recover ?? _CombatScreenState._knockTime,
      // The measured dash still accelerates into contact, but shows its
      // travel on the frames before it (the cubic hid it: critic C0-01).
      curve: lunge
          ? (reach != null ? Curves.easeInQuad : Curves.easeInCubic)
          : Curves.easeOutCubic,
      child: w,
    );
  }

  /// Resolve the body pose for the current flags. Pure; see [_combatant].
  _BodyPose _bodyPose({
    required double dir,
    required bool squash,
    required bool lunge,
    required bool knock,
    required bool braced,
    required Condition condition,
    StrikePlan? plan,
    EnemyStrikePlan? enemyPlan,
    bool windup = false,
    bool struck = false,
  }) {
    // Baseline: the hurt body slumps toward the ground and sags.
    final slump = condition.slump * dir;
    final sag = condition.sag;
    if (squash) {
      final lean = plan?.windupLean ?? enemyPlan?.windupLean ?? -0.07;
      final crouch = plan?.windupCrouch ?? enemyPlan?.windupCrouch ?? 0.88;
      final ms = plan?.windupMs ?? enemyPlan?.windupMs ?? (windup ? 190 : 90);
      return _BodyPose(
        lean: lean * dir + slump,
        scaleX: 1.0 + (1.0 - crouch) * 0.6, // keeps volume
        scaleY: crouch * sag,
        dx: -6.0 * dir,
        lift: 0.0,
        duration: _CombatScreenState._pace(ms),
        curve: Curves.easeOut,
      );
    }
    if (lunge) {
      final lean = plan?.strikeLean ?? enemyPlan?.strikeLean ?? 0.12;
      final stretch = plan?.strikeStretch ?? enemyPlan?.strikeStretch ?? 1.03;
      final ms = plan?.travelMs ?? enemyPlan?.travelMs ?? 250;
      // C0-01: a foe's body commits to the strike early (ease-out) while
      // the slide accelerates under it, so a hop rises through the dash and
      // comes down on the mark at contact ([struck]).
      final foe = plan == null && enemyPlan != null;
      return _BodyPose(
        lean: lean * dir,
        scaleX: 1.0 / math.sqrt(stretch),
        scaleY: stretch,
        dx: 0.0,
        lift: struck ? 0.0 : enemyPlan?.hop ?? 0.0,
        duration: _CombatScreenState._pace(struck ? 60 : ms),
        curve: struck
            ? Curves.easeIn
            : foe
            ? Curves.easeOutCubic
            : Curves.easeInCubic,
      );
    }
    if (knock) {
      // Head snaps back, knees give a little.
      return _BodyPose(
        lean: -0.10 * dir + slump,
        scaleX: 1.02,
        scaleY: 0.95 * sag,
        dx: 0.0,
        lift: 0.0,
        duration: _CombatScreenState._knockTime,
        curve: Curves.easeOutCubic,
      );
    }
    if (braced) {
      // Guard: weight back, knees bent, compact.
      return _BodyPose(
        lean: -0.06 * dir + slump * 0.5,
        scaleX: 1.03,
        scaleY: 0.95 * sag,
        dx: 0.0,
        lift: 0.0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      );
    }
    return _BodyPose(
      lean: slump,
      scaleX: 1.0,
      scaleY: sag,
      dx: 0.0,
      lift: 0.0,
      duration: _CombatScreenState._pace(plan?.recoverMs ?? 260),
      curve: Curves.easeOutCubic,
    );
  }
}

/// The enemy wind-up heat at full strength (danger red, ~1/3 over the body).
const Color _windupHeat = Color(0x55C24040);

/// One resolved body pose (see _combatant). Rotation about the feet.
class _BodyPose {
  final double lean; // rad, + tips toward screen-right
  final double scaleX;
  final double scaleY;
  final double dx; // px, applied before rotation
  final double lift; // fraction of height (hop)
  final Duration duration;
  final Curve curve;
  const _BodyPose({
    required this.lean,
    required this.scaleX,
    required this.scaleY,
    required this.dx,
    required this.lift,
    required this.duration,
    required this.curve,
  });
}

/// Static, allocation-light combat depth. The background PNG supplies distant
/// texture; this painter adds a readable horizon and floor so combatants no
/// longer float in a flat void. All geometry is normalized and cached by the
/// retained CustomPaint display list behind a RepaintBoundary.
class _CombatDioramaPainter extends CustomPainter {
  final bool boss;
  final bool elite;
  final int variant;
  final bool cracked;

  /// True over a painted backdrop: skip the drawn city, seams and pillars.
  final bool painted;
  const _CombatDioramaPainter({this.painted = false, this.cracked = false, this.variant = 0, required this.boss, required this.elite});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (!painted) _paintSunkenCity(canvas, size, variant, boss, elite);
    if (cracked) _paintRift(canvas, size, soft: painted);
    if (painted) {
      _paintFeet(canvas, size);
      return;
    }
    final horizon = h * 0.58;
    final floor = Path()
      ..moveTo(0, horizon)
      ..lineTo(w, horizon)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      floor,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF211727).withValues(alpha: 0.10),
            const Color(0xFF0B0710).withValues(alpha: 0.66),
          ],
        ).createShader(Rect.fromLTWH(0, horizon, w, h - horizon)),
    );

    // Receding floor seams converge on the central vanishing point.
    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0xFFB95B25).withValues(alpha: 0.13);
    for (final x in [0.08, 0.27, 0.73, 0.92]) {
      canvas.drawLine(Offset(w * 0.50, horizon), Offset(w * x, h), seam);
    }
    for (final y in [0.66, 0.78, 0.90]) {
      final t = (y - 0.58) / 0.42;
      final inset = (1 - t) * w * 0.28;
      canvas.drawLine(Offset(inset, h * y), Offset(w - inset, h * y), seam);
    }

    // Volumetric forge-light shafts descending diagonally through cavern haze.
    final shaftColor = Color(
      boss
          ? 0xFFDA3D24
          : elite
          ? 0xFFD97B2E
          : 0xFFF08A2C,
    );
    final shaft = Path()
      ..moveTo(w * 0.22, 0)
      ..lineTo(w * 0.44, 0)
      ..lineTo(w * 0.68, h * 0.88)
      ..lineTo(w * 0.34, h * 0.88)
      ..close();
    canvas.drawPath(
      shaft,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            shaftColor.withValues(alpha: boss ? 0.09 : 0.055),
            shaftColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h * 0.88)),
    );

    // Carved stone vaulted pillars framing the left and right cavern edges.
    final pillarPaint = Paint()..color = const Color(0xFF120C1A).withValues(alpha: 0.62);
    final pillarRim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = shaftColor.withValues(alpha: 0.18);
    final leftPillar = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.10, 0)
      ..quadraticBezierTo(w * 0.06, h * 0.28, w * 0.08, horizon)
      ..lineTo(0, horizon)
      ..close();
    final rightPillar = Path()
      ..moveTo(w, 0)
      ..lineTo(w * 0.90, 0)
      ..quadraticBezierTo(w * 0.94, h * 0.28, w * 0.92, horizon)
      ..lineTo(w, horizon)
      ..close();
    canvas.drawPath(leftPillar, pillarPaint);
    canvas.drawPath(rightPillar, pillarPaint);
    canvas.drawPath(leftPillar, pillarRim);
    canvas.drawPath(rightPillar, pillarRim);

    // Branching glowing magma fissures etched beneath the arena flagstones.
    final fissureGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = boss ? 1.8 : 1.3
      ..color = shaftColor.withValues(alpha: boss ? 0.28 : 0.19);
    final fissure = Path()
      ..moveTo(w * 0.18, h * 0.86)
      ..lineTo(w * 0.34, h * 0.81)
      ..lineTo(w * 0.49, h * 0.89)
      ..lineTo(w * 0.67, h * 0.82)
      ..lineTo(w * 0.83, h * 0.87);
    canvas.drawPath(fissure, fissureGlow);

    // A low ember pool anchors the duel. RadialGradient is direct paint (no
    // offscreen layer); alpha is deliberately restrained for text contrast.
    final emberPool = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.91),
      width: w * (boss ? 0.86 : 0.72),
      height: h * 0.20,
    );
    canvas.drawOval(
      emberPool,
      Paint()
        ..shader = RadialGradient(
          colors: [
            shaftColor.withValues(alpha: boss ? 0.24 : 0.15),
            const Color(0x00F08A2C),
          ],
        ).createShader(emberPool),
    );

    // Boss & Elite Arcane Floor Sigil Ring etched on the cavern floor.
    if (boss || elite) {
      final sigilRect = Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.89),
        width: w * (boss ? 0.66 : 0.54),
        height: h * 0.13,
      );
      final sigilPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = boss ? 1.3 : 1.0
        ..color = shaftColor.withValues(alpha: boss ? 0.36 : 0.24);
      canvas.drawOval(sigilRect, sigilPaint);
      canvas.drawOval(sigilRect.deflate(6), sigilPaint);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        final rx = sigilRect.width * 0.5;
        final ry = sigilRect.height * 0.5;
        final cx = sigilRect.center.dx;
        final cy = sigilRect.center.dy;
        canvas.drawLine(
          Offset(cx + math.cos(a) * rx * 0.80, cy + math.sin(a) * ry * 0.80),
          Offset(cx + math.cos(a) * rx * 1.04, cy + math.sin(a) * ry * 1.04),
          sigilPaint,
        );
      }
    }

    // Foreground silhouettes create a camera plane without consuming sprite
    // or texture memory.
    final rock = Paint()
      ..color = const Color(0xFF09070C).withValues(alpha: 0.82);
    final left = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.83)
      ..lineTo(w * 0.05, h * 0.78)
      ..lineTo(w * 0.11, h * 0.88)
      ..lineTo(w * 0.18, h)
      ..close();
    final right = Path()
      ..moveTo(w, h)
      ..lineTo(w, h * 0.80)
      ..lineTo(w * 0.95, h * 0.77)
      ..lineTo(w * 0.88, h * 0.89)
      ..lineTo(w * 0.82, h)
      ..close();
    canvas.drawPath(left, rock);
    canvas.drawPath(right, rock);
  }

  /// Light on the floor where the two bodies meet, and the boss sigil.
  void _paintFeet(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final light = boss
        ? const Color(0xFFDA3D24)
        : elite
        ? const Color(0xFFD97B2E)
        : const Color(0xFFF08A2C);
    final pool = Rect.fromCenter(
      center: Offset(w * .5, h * .93),
      width: w * .9,
      height: math.min(h * .3, 60),
    );
    canvas.drawOval(
      pool,
      Paint()
        ..shader = RadialGradient(
          colors: [light.withValues(alpha: boss ? .26 : .16), Colors.transparent],
        ).createShader(pool),
    );
    if (!boss && !elite) return;
    final ring = Rect.fromCenter(
      center: Offset(w * .5, h * .92),
      width: w * .7,
      height: math.min(h * .14, 26),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = light.withValues(alpha: .4);
    canvas.drawOval(ring, pen);
    canvas.drawOval(ring.deflate(5), pen);
  }

  @override
  bool shouldRepaint(covariant _CombatDioramaPainter old) =>
      old.painted != painted || old.cracked != cracked || old.boss != boss || old.elite != elite || old.variant != variant;
}

/// A painted backdrop behind the fighters. One static image layer: decoded at
/// screen width, never animated, with its top and bottom faded into the HUD.
class _StageArt extends StatelessWidget {
  const _StageArt(this.asset);
  final String asset;
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return RepaintBoundary(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                asset,
                fit: BoxFit.cover,
                alignment: const Alignment(0, .7),
                gaplessPlayback: true,
                cacheWidth: (mq.size.width * mq.devicePixelRatio)
                    .round()
                    .clamp(1, 1080),
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xCC141019),
                      Color(0x00141019),
                      Color(0x00141019),
                      Color(0xB3141019),
                    ],
                    stops: [0, .16, .82, 1],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

@visibleForTesting
CustomPainter debugCombatDioramaPainter({
  bool boss = false,
  bool elite = false,
}) => _CombatDioramaPainter(boss: boss, elite: elite);


/// Subtle runic shield crescent painted beside the delver whenever active
/// block > 0, so defense is physically visible on the stage.
class _HeroWardArcPainter extends CustomPainter {
  final double strength;
  const _HeroWardArcPainter({required this.strength});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      -size.width * 0.65,
      size.height * 0.08,
      size.width * 1.55,
      size.height * 0.84,
    );
    // Outer translucent runic ward aura.
    canvas.drawArc(
      rect,
      -math.pi * 0.36,
      math.pi * 0.72,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5.5
        ..color = EmberColors.block.withValues(alpha: 0.22 * strength),
    );
    // Crisp inner ward rim.
    canvas.drawArc(
      rect,
      -math.pi * 0.34,
      math.pi * 0.68,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.0
        ..color = EmberColors.block.withValues(alpha: 0.78 * strength),
    );
    // Bright specular highlight core.
    canvas.drawArc(
      rect.deflate(2.0),
      -math.pi * 0.16,
      math.pi * 0.32,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.1
        ..color = Colors.white.withValues(alpha: 0.55 * strength),
    );
  }

  @override
  bool shouldRepaint(covariant _HeroWardArcPainter old) =>
      old.strength != strength;
}
