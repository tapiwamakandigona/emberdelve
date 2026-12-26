// lib/ui/screens/combat/keep.dart — part of screens.dart (see library header there).
// The Keep rule on screen: the third verb, the Echo on a die, and the one line
// under a foe's name that says what it does to your dice.
part of '../../screens.dart';

const Color _tide = Color(0xFF6FD6C8);
const Color _ring = Color(0xFFFFD98A);

extension _KeepCombat on _CombatScreenState {
  bool get _keeps {
    final sim = widget.c.sim;
    return sim != null && keepCap(sim) > 0;
  }

  /// Keep the selected die, or take [die] back if it is already kept.
  void _keep([int? die]) {
    final target = die ?? selected;
    if (target == null || _busy) return;
    final events = widget.c.apply({'type': 'keep', 'die': target});
    Haptics.light();
    _ui(() => selected = null);
    final kept = _find(events, 'die_kept');
    if (kept != null) {
      _note(
        'KEPT · +${kept['echo']} NEXT',
        color: _tide,
        icon: Icons.graphic_eq,
      );
    }
  }

  /// A kept die lies still while the rest of the hand is thrown, so its chip
  /// must not see a new roll token.
  int _tokenFor(int die) {
    final p = widget.c.state?['player'] as Map?;
    final held =
        ((p?['echo'] as Map?)?['$die'] ?? (p?['kept'] as Map?)?['$die']) !=
        null;
    if (held && _heldToken[die] != null) return _heldToken[die]!;
    return _heldToken[die] = _rollGen * 4096 + (_reflyGen[die] ?? 0);
  }

  /// Extra words for blows only the Deep deals.
  void _announceDeep(List<Map<String, Object?>> events) {
    for (final e in events) {
      switch (e['type']) {
        case 'chilled':
          _note(
            'CHILLED −${e['amount']}',
            color: const Color(0xFFA9E4FF),
            icon: Icons.ac_unit,
            onEnemy: true,
          );
        case 'steam_burst':
          _present([e]);
          _spawnPop(e['amount'] as int, onPlayer: false);
          _note(
            'STEAM BURST',
            color: Colors.white,
            icon: Icons.cloud,
            onEnemy: true,
          );
        case 'mirror_guard':
          _note(
            'YOUR BLOW, +${e['amount']} GUARD',
            color: _tide,
            icon: Icons.flip,
            onEnemy: true,
          );
        case 'scales_even':
          _note(
            'EVEN ${e['even']} OF ${e['of']}',
            color: _ring,
            icon: Icons.balance,
            onEnemy: true,
          );
        case 'foe_spared':
          _note(
            'IT LETS YOU PASS',
            color: _ring,
            icon: Icons.balance,
            onEnemy: true,
          );
        case 'hp_paid':
          if (e['die'] != null) {
            _present([e]);
            _spawnPop(e['amount'] as int, onPlayer: true);
          }
        case 'act_opened':
          _shakeKey.currentState?.shake(0.7);
          _actSplash(e['no'] as int, e['act'] as String);
      }
    }
  }
}

/// The one-line rule printed under a foe's HP. Null for foes without one.
String? foeRule(BuildContext context, Map enemy) {
  final n = enemy['trait_n'];
  final rule = switch (enemy['trait']) {
    'shell' => tr(context, 'SHELL · HITS UNDER {n} HALVED', args: {'n': n!}),
    'swarm' => tr(context, 'SWARM · NO HIT OVER {n}', args: {'n': n!}),
    'hungry' => tr(context, 'HUNGRY · +{n} HIT PER KEPT DIE', args: {'n': n!}),
    'mirror' => tr(context, 'MIRROR · BEST HIT BECOMES GUARD'),
    'tax' => tr(context, 'DEBT · FIRST DIE −{n}', args: {'n': n!}),
    'scales' => tr(
      context,
      'SCALES · HIT {a} BLOCK {b} · EVEN {e}/{n}',
      args: {
        'a': enemy['weighed_attack'] ?? 0,
        'b': enemy['weighed_block'] ?? 0,
        'e': enemy['even'] ?? 0,
        'n': n!,
      },
    ),
    _ => null,
  };
  return rule;
}

/// Wildfire's opening guard in one breath: how much, how long, what follows.
String? crownLine(BuildContext context, Map enemy, Hunt? hunt) {
  if (hunt?.wild != true || enemy['boss'] != true || enemy['act'] != null) {
    return null;
  }
  final act = secondAct(enemy);
  if (act == null) return null;
  final next = act.moves.first;
  final verb = switch (next['kind']) {
    'charge' => 'CHARGE',
    'block' => 'BLOCK',
    'counter' => 'RIPOSTE',
    _ => 'HIT',
  };
  final guard = enemy['block'] as int? ?? 0;
  final then = tr(
    context,
    'NEXT: {act} · {verb} {n}',
    args: {
      'act': act.name.toUpperCase(),
      'verb': tr(context, verb),
      'n': next['amount'] as int,
    },
  );
  return guard > 0
      ? '${tr(context, 'GUARD {n} FADES THIS TURN', args: {'n': guard})} · $then'
      : then;
}

/// Echo on the die itself: a tide ring while it is kept, a number once it is
/// carried, and gold when another turn would add nothing more.
class _EchoDie extends StatelessWidget {
  const _EchoDie({required this.sim, required this.index, required this.child});
  final Sim? sim;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final s = sim;
    if (s == null || s.enemy == null || keepCap(s) <= 0) return child;
    final p = s.player;
    final kept = (p['assigned'] as Map?)?['$index'] == 'keep';
    final waiting = (p['kept'] as Map?)?['$index'] as Map?;
    final live = (p['echo'] as Map?)?['$index'] as int? ?? 0;
    final amount = kept
        ? echoAfterKeep(s, index)
        : waiting?['echo'] as int? ?? live;
    if (amount == 0) return child;
    final rings = waiting == null && !kept && echoRings(s, index);
    final color = rings ? _ring : _tide;
    return Semantics(
      label: kept
          ? 'Kept. Gains $amount next turn. Tap to take it back.'
          : 'Echo plus $amount${rings ? ', ringing' : ''}',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          child,
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey('echo-$index-$amount-$kept'),
                  tween: Tween(begin: Motion.instance.reduced ? 1 : 0, end: 1),
                  duration: Motion.instance.reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 620),
                  builder: (context, t, tag) => CustomPaint(
                    painter: _EchoRings(t, color, kept),
                    child: tag,
                  ),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: EmberColors.bg, width: 1.5),
                      ),
                      child: Text(
                        '+$amount',
                        style: EmberText.label.copyWith(
                          fontSize: 12,
                          color: EmberColors.bg,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EchoRings extends CustomPainter {
  const _EchoRings(this.t, this.color, this.kept);
  final double t;
  final Color color;
  final bool kept;
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * .4);
    final r = size.width * .5;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = kept ? 2.4 : 1.6
      ..color = color.withValues(alpha: kept ? .95 : .7);
    canvas.drawCircle(c, r, pen);
    if (t >= 1) return;
    for (final k in const [1.0, 1.35, 1.7]) {
      canvas.drawCircle(
        c,
        r * (1 + t * .45 * k),
        pen..color = color.withValues(alpha: (1 - t) * .55 / k),
      );
    }
  }

  @override
  bool shouldRepaint(_EchoRings old) =>
      old.t != t || old.color != color || old.kept != kept;
}

/// A boss opening its next act: same charred band as the entrance plate.
class _ActPlate extends StatelessWidget {
  const _ActPlate({
    super.key,
    required this.no,
    required this.name,
    required this.tip,
  });
  final int no;
  final String name;
  final String tip;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 2300),
        builder: (context, f, child) => Opacity(
          opacity:
              (f < .1
                      ? f / .1
                      : f > .85
                      ? (1 - f) / .15
                      : 1.0)
                  .clamp(0, 1),
          child: child,
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            vertical: Space.xl,
            horizontal: Space.l,
          ),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color(0x00061518),
                Color(0xF0061518),
                Color(0xF0061518),
                Color(0x00061518),
              ],
              stops: [0, .16, .84, 1],
            ),
            border: Border.symmetric(horizontal: BorderSide(color: _tide)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'ACT ${const ['I', 'II', 'III', 'IV'][no - 1]}',
                style: EmberText.micro.copyWith(letterSpacing: 4),
              ),
              const SizedBox(height: Space.xs),
              Text(
                name.toUpperCase(),
                textAlign: TextAlign.center,
                style: EmberText.h1.copyWith(color: _tide, letterSpacing: 3),
              ),
              const SizedBox(height: Space.xs),
              Text(tip, textAlign: TextAlign.center, style: EmberText.body),
            ],
          ),
        ),
      ),
    ),
  );
}
