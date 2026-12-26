// lib/ui/screens/tavern_hub_screen.dart — Tavern & Crucible Sub-Games + Bonus Levels.
// Features two playable mini-games (Cinder Roll push-your-luck dice duel &
// Anvil Strike blacksmith timing bar) plus six curated seeded Crucible routes.
import 'package:flutter/material.dart';

import '../../audio/audio_service.dart';
import '../../game/controller.dart';
import '../../data/crucible_catalog.dart';
import '../../sim/minigames.dart';
import '../fx.dart';
import '../haptics.dart';
import '../motion.dart';
import '../theme.dart';
import '../widgets.dart';

class TavernHubScreen extends StatefulWidget {
  final GameController c;
  final int initialTab;
  const TavernHubScreen(this.c, {super.key, this.initialTab = 0});

  @override
  State<TavernHubScreen> createState() => _TavernHubScreenState();
}

class _TavernHubScreenState extends State<TavernHubScreen>
    with TickerProviderStateMixin {
  late int _tab = widget.initialTab;
  int _seedCounter = 188;

  // Sub-game 1: Cinder Roll
  late CinderRollGame _cinder = CinderRollGame(seed: _seedCounter);
  int _cinderRollToken = 0;
  bool _cinderRewardClaimed = false;

  // Sub-game 2: Anvil Strike
  AnvilStrikeGame _anvil = AnvilStrikeGame();
  late final AnimationController _hammer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  );
  final GlobalKey<ShakeBoxState> _anvilShake = GlobalKey<ShakeBoxState>();
  String _anvilFeedback = 'Tap STRIKE when the spark hits the golden center!';
  Color _anvilFeedbackColor = EmberColors.textDim;
  int _anvilShockId = 0;

  @override
  void initState() {
    super.initState();
    if (!Motion.instance.reduced) {
      _hammer.repeat(reverse: true);
    } else {
      _hammer.value = 0.5;
    }
  }

  @override
  void dispose() {
    _hammer.dispose();
    super.dispose();
  }

  void _resetCinder() {
    setState(() {
      _seedCounter++;
      _cinder = CinderRollGame(seed: _seedCounter);
      _cinderRollToken++;
      _cinderRewardClaimed = false;
    });
  }

  void _cinderRoll() {
    Haptics.light();
    AudioService.instance?.playSfx('dice_roll');
    setState(() {
      _cinder.rollPlayer();
      _cinderRollToken++;
      _checkCinderPayout();
    });
  }

  void _cinderBank() {
    Haptics.medium();
    AudioService.instance?.playSfx('coin');
    setState(() {
      _cinder.bankPot();
      _checkCinderPayout();
    });
  }

  void _checkCinderPayout() {
    if (_cinder.playerWon == true && !_cinderRewardClaimed) {
      _cinderRewardClaimed = true;
      AudioService.instance?.playSfx('victory');
      widget.c.recordMiniGameReward(
        kind: 'cinder_roll',
        embers: 15,
        won: true,
      );
    }
  }

  void _strikeAnvil() {
    if (_anvil.finished) return;
    final res = _anvil.strike(_hammer.value);
    Haptics.medium();
    AudioService.instance?.playSfx(
      res.grade == AnvilGrade.perfect ? 'forge' : 'enemy_hit',
    );
    _anvilShake.currentState?.shake(
      res.grade == AnvilGrade.perfect ? 0.65 : 0.30,
    );
    setState(() {
      _anvilShockId++;
      _anvilFeedback = switch (res.grade) {
        AnvilGrade.perfect => 'PERFECT STRIKE! +2 Forged Sparks!',
        AnvilGrade.good => 'GOOD HIT! +1 Forged Spark.',
        AnvilGrade.miss => 'GLANCING BLOW! Aim for the golden core.',
      };
      _anvilFeedbackColor = switch (res.grade) {
        AnvilGrade.perfect => EmberColors.gold,
        AnvilGrade.good => EmberColors.ember,
        AnvilGrade.miss => EmberColors.danger,
      };
      if (res.finished) {
        _hammer.stop();
        widget.c.recordMiniGameReward(
          kind: 'anvil_strike',
          embers: res.totalEmbersReward,
          perfects: _anvil.perfectHits,
          won: _anvil.sparks >= 2,
        );
        _anvilFeedback =
            'Forged ${_anvil.sparks} Sparks — Earned +${res.totalEmbersReward} Embers!';
        _anvilFeedbackColor = EmberColors.gold;
      }
    });
  }

  void _resetAnvil() {
    setState(() {
      _anvil = AnvilStrikeGame();
      _anvilFeedback = 'Tap STRIKE when the spark hits the golden center!';
      _anvilFeedbackColor = EmberColors.textDim;
      if (!Motion.instance.reduced) {
        _hammer.repeat(reverse: true);
      } else {
        _hammer.value = 0.5;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.c,
      builder: (context, _) {
        final m = widget.c.meta;
        return Scaffold(
          backgroundColor: EmberColors.bg,
          body: Stack(
            fit: StackFit.expand,
            children: [
              const Vignette(strength: 0.48),
              const EmberDrift(count: 20, opacity: 0.7),
              SafeArea(
                child: ContentClamp(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Space.m,
                          Space.m,
                          Space.l,
                          Space.s,
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_back,
                                color: EmberColors.textPrimary,
                              ),
                              onPressed: () {
                                AudioService.instance?.playSfx('ui_back');
                                Navigator.of(context).pop();
                              },
                            ),
                            const Expanded(
                              child: Text(
                                'Tavern & Crucible',
                                style: EmberText.h1,
                              ),
                            ),
                            ResourcePip(
                              Icons.local_fire_department,
                              EmberColors.ember,
                              m.embers,
                              'EMBERS',
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.l,
                        ),
                        child: Row(
                          children: [
                            _tabChip(0, 'Cinder Roll', Icons.casino),
                            const SizedBox(width: Space.xs),
                            _tabChip(1, 'Anvil Strike', Icons.hardware),
                            const SizedBox(width: Space.xs),
                            _tabChip(2, 'Crucible', Icons.whatshot),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.m),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(
                            Space.l,
                            0,
                            Space.l,
                            Space.xl,
                          ),
                          child: switch (_tab) {
                            0 => _buildCinderRollTab(),
                            1 => _buildAnvilStrikeTab(),
                            _ => _buildCrucibleLevelsTab(),
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tabChip(int idx, String label, IconData icon) {
    final active = _tab == idx;
    return Expanded(
      child: GestureDetector(
        key: ValueKey('tavern-tab-$idx'),
        onTap: () {
          AudioService.instance?.playSfx('ui_tap', volume: 0.7);
          setState(() => _tab = idx);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: Space.s),
          decoration: BoxDecoration(
            color: active
                ? EmberColors.ember.withValues(alpha: 0.22)
                : EmberColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? EmberColors.ember : EmberColors.line,
              width: active ? 1.6 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: active ? EmberColors.gold : EmberColors.textDim,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EmberText.micro.copyWith(
                    color: active
                        ? EmberColors.textPrimary
                        : EmberColors.textDim,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCinderRollTab() {
    return Panel(
      padding: const EdgeInsets.all(Space.l),
      child: Column(
        children: [
          const Text('Cinder Roll · First to 30', style: EmberText.h2),
          const SizedBox(height: Space.xs),
          Text(
            'Roll 3 dice! Avoid rolling a 1 or your pot busts. Pairs add +4, Triples double!',
            textAlign: TextAlign.center,
            style: EmberText.bodyDim.copyWith(fontSize: 13),
          ),
          const SizedBox(height: Space.l),
          Row(
            children: [
              Expanded(
                child: _scoreTile(
                  'YOU',
                  _cinder.playerScore,
                  EmberColors.gold,
                ),
              ),
              const SizedBox(width: Space.m),
              Expanded(
                child: _scoreTile(
                  'POT',
                  _cinder.currentPot,
                  EmberColors.ember,
                ),
              ),
              const SizedBox(width: Space.m),
              Expanded(
                child: _scoreTile(
                  'KEEPER',
                  _cinder.houseScore,
                  EmberColors.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _cinder.lastDice.length; i++) ...[
                if (i > 0) const SizedBox(width: Space.m),
                DieChip(
                  'd6',
                  value: _cinder.lastDice[i],
                  maxed: _cinder.lastDice[i] == 6,
                  rollToken: _cinderRollToken,
                  tumbleDelayMs: i * 45,
                ),
              ],
            ],
          ),
          const SizedBox(height: Space.m),
          Text(
            _cinder.statusMessage,
            key: const ValueKey('cinder-status'),
            textAlign: TextAlign.center,
            style: EmberText.body.copyWith(
              color: _cinder.playerWon == true
                  ? EmberColors.gold
                  : EmberColors.textPrimary,
            ),
          ),
          const SizedBox(height: Space.l),
          if (_cinder.finished)
            SizedBox(
              width: double.infinity,
              child: EmberButton(
                'Play Again',
                key: const ValueKey('cinder-play-again'),
                primary: true,
                icon: Icons.replay,
                onTap: _resetCinder,
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: EmberButton(
                    _cinder.currentPot > 0 ? 'Push Luck' : 'Roll',
                    key: const ValueKey('cinder-roll-btn'),
                    primary: true,
                    dense: true,
                    icon: Icons.casino,
                    onTap: _cinderRoll,
                  ),
                ),
                const SizedBox(width: Space.m),
                Expanded(
                  child: EmberButton(
                    'Bank +${_cinder.currentPot}',
                    key: const ValueKey('cinder-bank-btn'),
                    dense: true,
                    icon: Icons.savings,
                    onTap: _cinder.currentPot > 0 ? _cinderBank : null,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildAnvilStrikeTab() {
    return ShakeBox(
      key: _anvilShake,
      child: Panel(
        padding: const EdgeInsets.all(Space.l),
        child: Column(
          children: [
            const Text('Anvil Strike · 3 Swings', style: EmberText.h2),
            const SizedBox(height: Space.xs),
            Text(
              'Tap STRIKE right in the golden core to forge Sparks into Embers!',
              textAlign: TextAlign.center,
              style: EmberText.bodyDim.copyWith(fontSize: 13),
            ),
            const SizedBox(height: Space.l),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _scoreTile(
                  'SWINGS',
                  AnvilStrikeGame.maxSwings - _anvil.swingsUsed,
                  EmberColors.textPrimary,
                ),
                _scoreTile('SPARKS', _anvil.sparks, EmberColors.gold),
                _scoreTile('PERFECTS', _anvil.perfectHits, EmberColors.ember),
              ],
            ),
            const SizedBox(height: Space.l),
            SizedBox(
              height: 54,
              width: double.infinity,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _hammer,
                    builder: (context, _) => CustomPaint(
                      size: const Size(double.infinity, 44),
                      painter: _AnvilBarPainter(
                        cursor: _hammer.value,
                        sweetCenter: _anvil.sweetCenter,
                        perfectHalf: _anvil.perfectHalfWidth,
                        goodHalf: _anvil.goodHalfWidth,
                      ),
                    ),
                  ),
                  if (_anvilShockId > 0)
                    SizedBox(
                      width: 90,
                      height: 90,
                      child: ImpactShockwave(
                        key: ValueKey('anvil-shock-$_anvilShockId'),
                        color: _anvilFeedbackColor,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Space.m),
            Text(
              _anvilFeedback,
              key: const ValueKey('anvil-feedback'),
              textAlign: TextAlign.center,
              style: EmberText.body.copyWith(color: _anvilFeedbackColor),
            ),
            const SizedBox(height: Space.l),
            SizedBox(
              width: double.infinity,
              child: _anvil.finished
                  ? EmberButton(
                      'Forge Again',
                      key: const ValueKey('anvil-reset-btn'),
                      primary: true,
                      icon: Icons.replay,
                      onTap: _resetAnvil,
                    )
                  : EmberButton(
                      'STRIKE!',
                      key: const ValueKey('anvil-strike-btn'),
                      primary: true,
                      icon: Icons.hardware,
                      onTap: _strikeAnvil,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCrucibleLevelsTab() {
    final cleared = widget.c.meta.clearedCrucibles;
    final completed = crucibleLevels.where((level) => cleared.contains(level.id)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: const EdgeInsets.all(Space.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Your Crucible journey', style: EmberText.h2),
              const SizedBox(height: Space.s),
              Text(
                '$completed / ${crucibleLevels.length} routes cleared',
                key: const ValueKey('crucible-progress'),
                style: EmberText.body,
              ),
              const SizedBox(height: Space.s),
              LinearProgressIndicator(
                value: completed / crucibleLevels.length,
                color: EmberColors.ember,
                backgroundColor: EmberColors.line,
                semanticsLabel:
                    'Crucible routes cleared: $completed of ${crucibleLevels.length}',
              ),
              const SizedBox(height: Space.s),
              const Text(
                'Fixed routes, no expiry. Try a different delver on replays. '
                'Bonus Embers are earned on every clear.',
                style: EmberText.micro,
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.m),
        for (final lvl in crucibleLevels) ...[
          Panel(
            key: ValueKey('crucible-${lvl.id}'),
            padding: const EdgeInsets.all(Space.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(
                      cleared.contains(lvl.id)
                          ? Icons.verified
                          : Icons.whatshot,
                      color: cleared.contains(lvl.id)
                          ? EmberColors.success
                          : EmberColors.ember,
                      size: 20,
                    ),
                    const SizedBox(width: Space.s),
                    Text(lvl.name, style: EmberText.h2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.s,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: EmberColors.gold.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: EmberColors.gold.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        lvl.badge,
                        style: EmberText.micro.copyWith(
                          color: EmberColors.gold,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.xs),
                Text(lvl.description, style: EmberText.body),
                const SizedBox(height: 4),
                Text(
                  lvl.ruleLine,
                  style: EmberText.micro.copyWith(color: EmberColors.textDim),
                ),
                const SizedBox(height: Space.m),
                SizedBox(
                  width: double.infinity,
                  child: EmberButton(
                    cleared.contains(lvl.id)
                        ? 'Replay ${lvl.name.split(': ').last}'
                        : 'Enter ${lvl.name.split(': ').last}',
                    key: ValueKey('enter-${lvl.id}'),
                    primary: !cleared.contains(lvl.id),
                    dense: true,
                    icon: Icons.bolt,
                    onTap: () {
                      Navigator.of(context).pop();
                      widget.c.startCrucibleLevel(lvl);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.m),
        ],
      ],
    );
  }

  Widget _scoreTile(String label, int val, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
    decoration: BoxDecoration(
      color: const Color(0xFF171021),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: EmberColors.line),
    ),
    child: Column(
      children: [
        Text(label, style: EmberText.micro),
        const SizedBox(height: 2),
        Text(
          '$val',
          style: EmberText.value.copyWith(fontSize: 22, color: color),
        ),
      ],
    ),
  );
}

class _AnvilBarPainter extends CustomPainter {
  final double cursor;
  final double sweetCenter;
  final double perfectHalf;
  final double goodHalf;
  const _AnvilBarPainter({
    required this.cursor,
    required this.sweetCenter,
    required this.perfectHalf,
    required this.goodHalf,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final track = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, size.height * 0.22, size.width, size.height * 0.56),
      const Radius.circular(8),
    );
    canvas.drawRRect(track, Paint()..color = const Color(0xFF171021));

    // Good warm zone.
    final gLeft = ((sweetCenter - goodHalf).clamp(0.0, 1.0)) * size.width;
    final gRight = ((sweetCenter + goodHalf).clamp(0.0, 1.0)) * size.width;
    canvas.drawRect(
      Rect.fromLTRB(gLeft, track.top + 2, gRight, track.bottom - 2),
      Paint()..color = EmberColors.ember.withValues(alpha: 0.42),
    );

    // Golden perfect core.
    final pLeft = ((sweetCenter - perfectHalf).clamp(0.0, 1.0)) * size.width;
    final pRight = ((sweetCenter + perfectHalf).clamp(0.0, 1.0)) * size.width;
    canvas.drawRect(
      Rect.fromLTRB(pLeft, track.top + 2, pRight, track.bottom - 2),
      Paint()..color = EmberColors.gold.withValues(alpha: 0.85),
    );

    canvas.drawRRect(
      track,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = EmberColors.line,
    );

    // Moving glowing hammer spark cursor.
    final cx = cursor.clamp(0.0, 1.0) * size.width;
    canvas.drawLine(
      Offset(cx, 2),
      Offset(cx, size.height - 2),
      Paint()
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(cx, size.height * 0.5),
      7.5,
      Paint()..color = const Color(0xFFFFF4C2),
    );
  }

  @override
  bool shouldRepaint(covariant _AnvilBarPainter old) =>
      old.cursor != cursor ||
      old.sweetCenter != sweetCenter ||
      old.perfectHalf != perfectHalf;
}
