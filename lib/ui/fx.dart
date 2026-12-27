// lib/ui/fx.dart — shared programmatic effects: ambient ember drift, ember
// burst (death dissolve), screen shake, damage number pops, vignette, and the
// flame-wipe / fade-through-black phase transitions. Everything here is drawn
// (no image assets) and allocation-light: particle parameters are precomputed
// once, painters reuse Paint objects, and every animated layer sits behind a
// RepaintBoundary so it never invalidates the scene around it.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'motion.dart';
import 'theme.dart';

// ---------------------------------------------------------------------------
// Ambient ember drift — slow rising sparks (title / map / rest / summary).
// ---------------------------------------------------------------------------
class EmberDrift extends StatefulWidget {
  final int count;
  final double opacity;
  final bool falling; // defeat variant: embers sink and die instead of rise
  // Hearth colors (v0.3.3): optional cosmetic tint. Null = the classic
  // emberglow palette, byte-identical to pre-theme rendering.
  final Color? warm;
  final Color? bright;
  const EmberDrift({
    super.key,
    this.count = 26,
    this.opacity = 1.0,
    this.falling = false,
    this.warm,
    this.bright,
  });

  @override
  State<EmberDrift> createState() => _EmberDriftState();
}

class _EmberDriftState extends State<EmberDrift>
    with SingleTickerProviderStateMixin {
  // Created eagerly in initState: as a lazy `late final` initializer this
  // was first touched by dispose() when reduce motion kept build() from
  // ever reading it — and creating a ticker during unmount crashes on the
  // TickerMode ancestor lookup (THE WALKED PATH teardown, 2026-09-01).
  late final AnimationController _t;

  @override
  void initState() {
    super.initState();
    _t = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
    // Reduce motion (v0.16.0): drifting particles are pure motion, so under
    // reduce they vanish entirely (absence is calmer than a freeze-frame)
    // and the ticker stops — no repaints for an invisible layer.
    Motion.instance.addListener(_onMotion);
    if (!Motion.instance.reduced) _t.repeat();
  }

  void _onMotion() {
    if (!mounted) return;
    setState(() {
      if (Motion.instance.reduced) {
        _t.stop();
      } else if (!_t.isAnimating) {
        _t.repeat();
      }
    });
  }

  @override
  void dispose() {
    Motion.instance.removeListener(_onMotion);
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (Motion.instance.reduced) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _EmberDriftPainter(
            _t,
            widget.count,
            opacity: widget.opacity,
            falling: widget.falling,
            warm: widget.warm,
            bright: widget.bright,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _EmberDriftPainter extends CustomPainter {
  final Animation<double> t;
  final int count;
  final double opacity;
  final bool falling;
  final Color warm;
  final Color bright;
  final Paint _p = Paint();
  _EmberDriftPainter(
    this.t,
    this.count, {
    this.opacity = 1.0,
    this.falling = false,
    Color? warm,
    Color? bright,
  }) : warm = warm ?? const Color(0xFF7A3A16),
       bright = bright ?? EmberColors.gold,
       super(repaint: t);

  // Deterministic per-particle pseudo-random from index (no Random allocs).
  double _h(int i, int salt) {
    final v = math.sin(i * 127.1 + salt * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final time = t.value;
    for (var i = 0; i < count; i++) {
      final speed = 0.35 + _h(i, 1) * 0.75;
      final phase = _h(i, 2);
      var frac = (time * speed + phase) % 1.0;
      if (falling) frac = 1.0 - frac;
      final y = size.height * (1.06 - frac * 1.12);
      final wobble =
          math.sin((time * 6.28 * (1.5 + _h(i, 3))) + i) * (6 + _h(i, 4) * 14);
      final x = size.width * _h(i, 5) + wobble;
      final flicker =
          0.35 + 0.65 * (0.5 + 0.5 * math.sin(time * 6.28 * 3 + i * 1.7));
      // Embers cool as they climb (or as they die, when falling).
      final heat = falling ? frac : 1.0 - frac * 0.7;
      final color = Color.lerp(warm, bright, heat * _h(i, 6))!;
      final a = (flicker * heat * opacity).clamp(0.0, 1.0);
      if (a <= 0.01) continue;
      _p.color = color.withValues(alpha: a);
      canvas.drawCircle(Offset(x, y), 1.2 + _h(i, 7) * 2.2 * heat, _p);
    }
  }

  @override
  bool shouldRepaint(covariant _EmberDriftPainter old) => false;
}

// ---------------------------------------------------------------------------
// Ember burst — one-shot dissolve cloud (deaths). Plays once, then holds
// empty; the parent removes it when choreography ends.
// ---------------------------------------------------------------------------
class EmberBurst extends StatefulWidget {
  final Duration duration;
  final int count;
  const EmberBurst({
    super.key,
    this.duration = const Duration(milliseconds: 700),
    this.count = 26,
  });

  @override
  State<EmberBurst> createState() => _EmberBurstState();
}

class _EmberBurstState extends State<EmberBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..forward();

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _EmberBurstPainter(_t, widget.count),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _EmberBurstPainter extends CustomPainter {
  final Animation<double> t;
  final int count;
  final Paint _p = Paint();
  _EmberBurstPainter(this.t, this.count) : super(repaint: t);

  double _h(int i, int salt) {
    final v = math.sin(i * 269.5 + salt * 183.3) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final f = Curves.easeOut.transform(t.value);
    if (f >= 1.0) return;
    final cx = size.width / 2;
    final cy = size.height * 0.55;
    final center = Offset(cx, cy);
    // Hot core flash in the first 30% of the death dissolve.
    if (f < 0.32) {
      final kf = 1.0 - (f / 0.32);
      _p
        ..style = PaintingStyle.fill
        ..color = const Color(0xFFFFF4D2).withValues(alpha: 0.65 * kf * kf);
      canvas.drawCircle(center, size.shortestSide * (0.14 + f * 0.45), _p);
    }
    // Expanding molten shockwave ring.
    final ringFade = (1.0 - f).clamp(0.0, 1.0);
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = (3.4 * ringFade).clamp(0.6, 3.4)
      ..color = EmberColors.gold.withValues(alpha: 0.55 * ringFade * ringFade);
    canvas.drawCircle(center, size.shortestSide * (0.10 + f * 0.52), _p);
    // Velocity-stretched sparks fly out, curl upward, and cool.
    _p.style = PaintingStyle.fill;
    for (var i = 0; i < count; i++) {
      final ang = _h(i, 1) * math.pi * 2;
      final maxDist = 16 + _h(i, 2) * size.shortestSide * 0.60;
      final dist = maxDist * f;
      final prevDist = maxDist * math.max(0.0, f - 0.08);
      final x = cx + math.cos(ang) * dist;
      final y = cy + math.sin(ang) * dist * 0.72 - f * f * 30;
      final px = cx + math.cos(ang) * prevDist;
      final py = cy + math.sin(ang) * prevDist * 0.72 - math.max(0.0, f - 0.08) * math.max(0.0, f - 0.08) * 30;
      final a = ((1.0 - f) * (0.55 + _h(i, 3) * 0.45)).clamp(0.0, 1.0);
      final col = Color.lerp(
        const Color(0xFFFFF0B8),
        const Color(0xFF8C2F12),
        (f * 1.25).clamp(0.0, 1.0),
      )!.withValues(alpha: a);
      final rad = (1.0 - f * 0.55) * (1.4 + _h(i, 4) * 2.4);
      if (i.isEven && f < 0.75) {
        _p
          ..style = PaintingStyle.stroke
          ..strokeWidth = rad * 0.9
          ..strokeCap = StrokeCap.round
          ..color = col;
        canvas.drawLine(Offset(px, py), Offset(x, y), _p);
        _p.style = PaintingStyle.fill;
      } else {
        _p.color = col;
        canvas.drawCircle(Offset(x, y), rad, _p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EmberBurstPainter old) => false;
}

// ---------------------------------------------------------------------------
// Screen shake — wrap a subtree; call shake(magnitude 0..1) via the key.
// ---------------------------------------------------------------------------
class ShakeBox extends StatefulWidget {
  final Widget child;
  const ShakeBox({super.key, required this.child});
  @override
  ShakeBoxState createState() => ShakeBoxState();
}

class ShakeBoxState extends State<ShakeBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );
  double _mag = 0;

  /// magnitude 0..1 scales displacement 0..10 px (design-system: shake on
  /// hits, bigger hits shake harder).
  void shake(double magnitude) {
    // Reduce motion (v0.16.0): displacement is exactly what vestibular
    // players need gone. The hit still lands its flash/sfx/haptic beats.
    if (Motion.instance.reduced) return;
    _mag = magnitude.clamp(0.0, 1.0);
    _t.forward(from: 0);
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      // Perf (2026-07-25): the shake translated the ENTIRE screen (since
      // C4-04 only the combat stage), and
      // without a boundary the translation repainted every render object
      // under it on all ~14 frames of the shake — the single most expensive
      // thing in a hit. As a repaint boundary the shaken content is a cached
      // layer that the transform simply re-composites.
      child: RepaintBoundary(child: widget.child),
      builder: (context, child) {
        final f = _t.isAnimating ? (1.0 - _t.value) : 0.0;
        // Trauma-squared decay with crisp directional hit-kick (pure
        // translation so stage callouts stay razor-sharp and never drift).
        final trauma = f * f;
        final amp = _mag * 12.0 * trauma;
        final dx = math.sin(_t.value * 40) * amp;
        final dy = math.cos(_t.value * 31) * amp * 0.65;
        return Transform.translate(offset: Offset(dx, dy), child: child);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Damage pop — a number that pops, arcs, and fades. Spawned in a Stack.
// ---------------------------------------------------------------------------
/// Bound a pop's painted box over its visible life by sampling its motion
/// (scale about the box centre, then translate — the same order the widgets
/// paint). Frames at opacity < 0.05 are invisible and ignored.
EdgeInsets _sweep(
  Size size,
  ({Offset offset, double scale, double alpha}) Function(double f) motion,
) {
  var l = 0.0, t = 0.0, r = 0.0, b = 0.0;
  for (var i = 0; i <= 200; i++) {
    final m = motion(i / 200);
    if (m.alpha < 0.05) continue;
    final gx = (m.scale - 1) * size.width / 2;
    final gy = (m.scale - 1) * size.height / 2;
    l = math.max(l, gx - m.offset.dx);
    r = math.max(r, gx + m.offset.dx);
    t = math.max(t, gy - m.offset.dy);
    b = math.max(b, gy + m.offset.dy);
  }
  return EdgeInsets.fromLTRB(l, t, r, b);
}

class DamagePop extends StatefulWidget {
  final int amount;
  final bool blocked;
  final bool onPlayer; // arcs left for player hits, right for enemy hits
  final VoidCallback onDone;

  /// How far the number climbs (logical px) and drifts sideways. The stage
  /// shrinks these on short screens so the arc never leaves its lane
  /// (experimental loop C0-03); the defaults are the original arc.
  final double rise;
  final double drift;
  const DamagePop({
    super.key,
    required this.amount,
    required this.onDone,
    this.blocked = false,
    this.onPlayer = false,
    this.rise = defaultRise,
    this.drift = defaultDrift,
  });

  static const double defaultRise = 46;
  static const double defaultDrift = 26;
  static const Duration life = Duration(milliseconds: 650);

  static TextStyle styleFor({required bool blocked}) => TextStyle(
    fontFamily: 'Inter',
    fontSize: blocked ? 14 : 26,
    fontWeight: FontWeight.w800,
  );

  /// C2-04: the number is drawn over whatever the hit just did to the
  /// body — most often the foe's pure-white flash, where gold on white is
  /// about 1.5:1. A hard 2 dp outline in the stage's darkest ink (eight
  /// unblurred offsets, so it is one Text and one glyph run) keeps it
  /// readable on any backdrop; the soft drop shadow still lifts it off the
  /// floor. Shadows do not change layout, so [styleFor] still measures it.
  static const Color outline = Color(0xFF1A1016);
  static const double outlineWidth = 2;
  static final List<Shadow> _ink = [
    for (var i = 0; i < 8; i++)
      Shadow(
        color: outline,
        offset: Offset(
          outlineWidth * math.cos(i * math.pi / 4),
          outlineWidth * math.sin(i * math.pi / 4),
        ),
      ),
    const Shadow(color: Colors.black, offset: Offset(0, 3), blurRadius: 3),
  ];

  static TextStyle inkFor({required bool blocked, required Color color}) =>
      styleFor(blocked: blocked).copyWith(color: color, shadows: _ink);

  /// The arc at progress [f] (0..1): offset, scale and opacity. The ONE
  /// definition of the motion — [build] paints it and [sweep] bounds it.
  static ({Offset offset, double scale, double alpha}) motion(
    double f, {
    double rise = defaultRise,
    double drift = defaultDrift,
    bool onPlayer = false,
  }) {
    // Pop in (overshoot), arc up-and-away, fade in the last 40%.
    final scale = f < 0.18
        ? 0.4 +
              (f / 0.18) *
                  0.9 // 0.4 -> 1.3
        // Clamp: at f == 1.0 the division can land a hair above 1.0
        // (1.0000000000000002), which trips Curve.transform's assert on
        // the pop's final frame — every damage pop, every debug frame.
        : 1.3 -
              Curves.easeOut.transform(((f - 0.18) / 0.82).clamp(0.0, 1.0)) *
                  0.3;
    final dir = onPlayer ? -1.0 : 1.0;
    final e = Curves.easeOut.transform(f.clamp(0.0, 1.0));
    final dx = dir * drift * e;
    // Gravity keeps the original 18/46 ratio at any rise.
    final dy = -rise * e + rise * (18 / 46) * f * f;
    final alpha = f < 0.6 ? 1.0 : 1.0 - (f - 0.6) / 0.4;
    return (offset: Offset(dx, dy), scale: scale, alpha: alpha.clamp(0, 1));
  }

  /// How far the painted number can stray outside its resting box of
  /// [size] over its whole visible life (frames with opacity >= 0.05).
  static EdgeInsets sweep(
    Size size, {
    double rise = defaultRise,
    double drift = defaultDrift,
    bool onPlayer = false,
  }) => _sweep(
    size,
    (f) => motion(f, rise: rise, drift: drift, onPlayer: onPlayer),
  );

  @override
  State<DamagePop> createState() => _DamagePopState();
}

class _DamagePopState extends State<DamagePop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: DamagePop.life,
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Gold is what you did, red is what was done to you.
    final color = widget.blocked
        ? EmberColors.block
        : widget.onPlayer
        ? const Color(0xFFFF6B5E)
        : EmberColors.gold;
    final text = widget.blocked ? 'BLOCKED' : '-${widget.amount}';
    return AnimatedBuilder(
      animation: _t,
      builder: (context, _) {
        final f = _t.value;
        // Reduce motion (v0.16.0): the number is information and stays; the
        // overshoot-pop and arc are motion and go. Appears in place, holds,
        // fades on the same clock.
        if (Motion.instance.reduced) {
          final alpha = f < 0.6 ? 1.0 : 1.0 - (f - 0.6) / 0.4;
          return Opacity(
            opacity: alpha.clamp(0.0, 1.0),
            child: Text(
              text,
              style: DamagePop.inkFor(blocked: widget.blocked, color: color),
            ),
          );
        }
        final m = DamagePop.motion(
          f,
          rise: widget.rise,
          drift: widget.drift,
          onPlayer: widget.onPlayer,
        );
        return Transform.translate(
          offset: m.offset,
          child: Transform.scale(
            scale: m.scale,
            child: Opacity(
              opacity: m.alpha,
              child: Text(
                text,
                style: DamagePop.inkFor(blocked: widget.blocked, color: color),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Text pop — DamagePop's language for words: pop in with overshoot, drift up,
// fade. Used for combo call-outs, exact-kill/overkill moments, burn ticks.
// ---------------------------------------------------------------------------
class TextPop extends StatefulWidget {
  final String text;
  final Color color;
  final double fontSize;
  final IconData? icon;
  final VoidCallback onDone;
  // v0.3.10: call-outs used to live exactly 1s (fading from 0.65s) — tester
  // feedback: "some text is on the screen but it's so fast I can't quite
  // read it". Combat call-outs now pass ~2s; the float/fade curve is a
  // fraction of the duration, so longer pops drift and fade proportionally.
  final Duration duration;

  /// Drift-up distance and pop-in overshoot. The stage passes smaller values
  /// when a call-out's lane is short or narrow (experimental loop C0-03);
  /// the defaults are the original motion.
  final double rise;
  final double overshoot;
  const TextPop({
    super.key,
    required this.text,
    required this.onDone,
    this.color = EmberColors.gold,
    this.fontSize = 18,
    this.duration = const Duration(milliseconds: 1000),
    this.icon,
    this.rise = defaultRise,
    this.overshoot = defaultOvershoot,
  });

  static const double defaultRise = 34;
  static const double defaultOvershoot = 1.25;

  static TextStyle styleFor(double fontSize) => TextStyle(
    fontFamily: 'Inter',
    fontSize: fontSize,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.2,
  );

  /// The call-out at progress [f] (0..1). The ONE definition of the motion
  /// — [build] paints it and [sweep] bounds it.
  static ({Offset offset, double scale, double alpha}) motion(
    double f, {
    double rise = defaultRise,
    double overshoot = defaultOvershoot,
  }) {
    // Pop in (overshoot), drift up, fade in the last 35%.
    final scale = f < 0.16
        ? 0.5 + (f / 0.16) * (overshoot - 0.5)
        // Same float-overshoot clamp as DamagePop above.
        : overshoot -
              Curves.easeOut.transform(((f - 0.16) / 0.84).clamp(0.0, 1.0)) *
                  (overshoot - 1.0);
    final dy = -rise * Curves.easeOut.transform(f.clamp(0.0, 1.0));
    final alpha = f < 0.65 ? 1.0 : 1.0 - (f - 0.65) / 0.35;
    return (offset: Offset(0, dy), scale: scale, alpha: alpha.clamp(0, 1));
  }

  /// Natural (unscaled) size of a call-out: icon + gap + text.
  static Size measure(
    String text, {
    double fontSize = 18,
    bool hasIcon = false,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: styleFor(fontSize)),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final iconW = hasIcon ? fontSize + 2 + 4 : 0.0;
    final size = Size(
      tp.width + iconW,
      hasIcon ? math.max(tp.height, fontSize + 2) : tp.height,
    );
    tp.dispose();
    return size;
  }

  /// How far the painted call-out can stray outside its resting box of
  /// [size] over its visible life (frames with opacity >= 0.05).
  static EdgeInsets sweep(
    Size size, {
    double rise = defaultRise,
    double overshoot = defaultOvershoot,
  }) => _sweep(size, (f) => motion(f, rise: rise, overshoot: overshoot));

  @override
  State<TextPop> createState() => _TextPopState();
}

class _TextPopState extends State<TextPop> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      builder: (context, _) {
        final f = _t.value;
        final m = TextPop.motion(
          f,
          rise: widget.rise,
          overshoot: widget.overshoot,
        );
        return Transform.translate(
          offset: m.offset,
          child: Transform.scale(
            scale: m.scale,
            child: Opacity(
              opacity: m.alpha,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    Icon(
                      widget.icon,
                      size: widget.fontSize + 2,
                      color: widget.color,
                      shadows: const [
                        Shadow(color: Colors.black, blurRadius: 4),
                      ],
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    widget.text,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: widget.fontSize,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: widget.color,
                      shadows: const [
                        Shadow(color: Colors.black, blurRadius: 4),
                        Shadow(
                          color: Colors.black,
                          offset: Offset(0, 2),
                          blurRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Vignette — soft dark edges; sells "lit from the middle/below".
// ---------------------------------------------------------------------------
class Vignette extends StatelessWidget {
  final double strength;
  const Vignette({super.key, this.strength = 0.5});
  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, 0.15),
            radius: 1.25,
            colors: [
              Colors.transparent,
              Colors.black.withValues(alpha: strength),
            ],
            stops: const [0.55, 1.0],
          ),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Phase switcher — flame-wipe smash-cut into combat, fade-through-black for
// everything else (kills the stock AnimatedSwitcher cross-fade).
// ---------------------------------------------------------------------------
class PhaseSwitcher extends StatefulWidget {
  final String phaseKey;
  final Widget child;

  /// Phases that get the flame wipe when entered (map -> combat smash cut).
  final bool flameWipe;
  const PhaseSwitcher({
    super.key,
    required this.phaseKey,
    required this.child,
    this.flameWipe = false,
  });

  @override
  State<PhaseSwitcher> createState() => _PhaseSwitcherState();
}

class _PhaseSwitcherState extends State<PhaseSwitcher>
    with SingleTickerProviderStateMixin {
  // Created eagerly in initState: a lazy `late` controller would otherwise be
  // constructed during dispose() when no transition ever ran.
  late final AnimationController _t;

  @override
  void initState() {
    super.initState();
    _t = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
  }

  Widget? _old;
  String? _oldKey;
  bool _wipe = false;

  @override
  void didUpdateWidget(PhaseSwitcher prev) {
    super.didUpdateWidget(prev);
    if (prev.phaseKey != widget.phaseKey) {
      _old = prev.child;
      _oldKey = prev.phaseKey;
      // Reduce motion (2026-09-01 stillness audit): the flame wipe is a
      // full-screen displacement sweep — under reduce it falls back to the
      // plain fade-to-black, an opacity-only dissolve (the standard
      // reduced-motion substitute for movement).
      _wipe = widget.flameWipe && !Motion.instance.reduced;
      _t
        ..duration = Duration(milliseconds: _wipe ? 520 : 380)
        ..forward(from: 0).whenComplete(() {
          if (mounted) setState(() => _old = null);
        });
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The tree SHAPE here is identical whether idle or transitioning:
    // AnimatedBuilder > Stack > [KeyedSubtree(screen), IgnorePointer(overlay)].
    // It used to collapse to a bare `widget.child` when idle, which changed
    // the element tree's shape at both ENDS of every transition and made
    // Flutter remount the visible screen from scratch — the map screen's
    // delver walk and follow-scroll restarted mid-flight ~190ms after
    // arriving, reading as progression glitching back and forth after every
    // encounter (owner report 2026-08-11). Keeping the wrapper permanent
    // preserves the screen State across the transition settling; the
    // KeyedSubtree key only changes at the midpoint reveal, which is the one
    // remount we actually want.
    return AnimatedBuilder(
      animation: _t,
      builder: (context, _) {
        final transitioning = _old != null;
        final f = _t.value;
        // Old covers the first half, new reveals in the second.
        final showNew = !transitioning || f >= 0.5;
        // PERF (v0.180.0 The Quiet Shell): the veil and the screen sit in
        // their own permanent boundaries. Without them every frame of the
        // fade-through-black re-rasterized the whole screen beneath it
        // (~100 paints/frame for the 380ms, summary_probe); boxed, a veil
        // frame is the veil. Permanent, so the tree shape never changes
        // (see above).
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: KeyedSubtree(
                key: ValueKey('ps-${showNew ? widget.phaseKey : _oldKey}'),
                child: showNew ? widget.child : _old!,
              ),
            ),
            IgnorePointer(
              child: RepaintBoundary(
                child: !transitioning
                    ? const SizedBox.shrink()
                    : _wipe
                    ? CustomPaint(
                        painter: _FlameWipePainter(f),
                        size: Size.infinite,
                      )
                    : Container(
                        color: Colors.black.withValues(
                          alpha: (1.0 - (2 * f - 1).abs()).clamp(0.0, 1.0),
                        ),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A wall of flame sweeping up: covers 0->0.5, reveals 0.5->1. The leading
/// edge is a jagged sin ridge with hot gradient + spark dots.
class _FlameWipePainter extends CustomPainter {
  final double f;
  final Paint _fill = Paint();
  final Paint _spark = Paint();
  _FlameWipePainter(this.f);

  @override
  void paint(Canvas canvas, Size size) {
    final covering = f < 0.5;
    final p = covering ? f / 0.5 : (f - 0.5) / 0.5;
    // Edge position: sweeps bottom->top covering, keeps sweeping revealing.
    final edgeY = covering
        ? size.height * (1.05 - 1.25 * Curves.easeIn.transform(p))
        : size.height * (-0.2 - 1.0 * Curves.easeOut.transform(p)) +
              size.height * 1.05;
    // Filled region: below edge when covering, above edge when revealing.
    final path = Path();
    const teeth = 14;
    path.moveTo(0, edgeY);
    for (var i = 0; i <= teeth; i++) {
      final x = size.width * i / teeth;
      final y = edgeY + math.sin(i * 2.7 + f * 20) * 22 - (i.isEven ? 14 : 0);
      path.lineTo(x, y);
    }
    if (covering) {
      path.lineTo(size.width, size.height + 40);
      path.lineTo(0, size.height + 40);
    } else {
      path.lineTo(size.width, -40);
      path.lineTo(0, -40);
    }
    path.close();
    _fill.shader = LinearGradient(
      begin: covering ? Alignment.topCenter : Alignment.bottomCenter,
      end: covering ? Alignment.bottomCenter : Alignment.topCenter,
      colors: const [
        Color(0xFFFFD98A), // hot leading edge
        Color(0xFFF08A2C),
        Color(0xFF7A2E10),
        Color(0xFF150A05), // charred body
      ],
      stops: const [0.0, 0.12, 0.38, 1.0],
    ).createShader(Rect.fromLTWH(0, edgeY - 30, size.width, size.height));
    canvas.drawPath(path, _fill);
    // Sparks along the edge.
    for (var i = 0; i < 20; i++) {
      final v = math.sin(i * 127.1) * 43758.5453;
      final h = v - v.floorToDouble();
      final x = size.width * h;
      final y = edgeY + math.sin(i * 3.3 + f * 24) * 30 - 12;
      _spark.color = EmberColors.gold.withValues(
        alpha: 0.4 + 0.6 * ((i % 3) / 3),
      );
      canvas.drawCircle(Offset(x, y), 1.5 + (i % 3).toDouble(), _spark);
    }
  }

  @override
  bool shouldRepaint(covariant _FlameWipePainter old) => old.f != f;
}

// ---------------------------------------------------------------------------
// Route transition — fade-through-black instead of the stock Material slide.
// ---------------------------------------------------------------------------
Route<T> emberRoute<T>(WidgetBuilder builder) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, _, __) => builder(context),
    transitionsBuilder: (context, anim, _, child) {
      // In: hold black until 45%, then fade up. Out: mirror.
      final fade = CurvedAnimation(
        parent: anim,
        curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
      );
      return Container(
        color: Colors.black,
        child: FadeTransition(opacity: fade, child: child),
      );
    },
  );
}

/// Programmatic camp-fire: layered flickering flame blobs + ground glow.
/// Used on the title screen next to the idling delver.
class CampFire extends StatefulWidget {
  final double size;
  // Hearth colors (v0.3.3): optional cosmetic tint. Null = classic flame.
  final Color? warm;
  final Color? bright;
  const CampFire({super.key, this.size = 44, this.warm, this.bright});
  @override
  State<CampFire> createState() => _CampFireState();
}

class _CampFireState extends State<CampFire>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t;

  @override
  void initState() {
    super.initState();
    _t = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    Motion.instance.addListener(_syncMotion);
    _syncMotion();
  }

  void _syncMotion() {
    if (Motion.instance.reduced) {
      // Keep the hearth visible, but stop its decorative motion and ticker.
      _t.stop();
      _t.value = 0.25;
    } else if (!_t.isAnimating) {
      _t.repeat();
    }
  }

  @override
  void dispose() {
    Motion.instance.removeListener(_syncMotion);
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _CampFirePainter(_t, warm: widget.warm, bright: widget.bright),
        size: Size(widget.size, widget.size * 1.3),
      ),
    );
  }
}

class _CampFirePainter extends CustomPainter {
  final Animation<double> t;
  // Flame layer palette: deep outer, mid body, hot core, ground glow.
  final Color outer;
  final Color mid;
  final Color core;
  final Color glow;
  final Paint _p = Paint();
  _CampFirePainter(this.t, {Color? warm, Color? bright})
    : outer = warm != null
          ? Color.lerp(warm, Colors.black, 0.25)!
          : const Color(0xFF9C3A10),
      mid = warm != null && bright != null
          ? Color.lerp(warm, bright, 0.55)!
          : EmberColors.ember,
      core = bright != null
          ? Color.lerp(bright, Colors.white, 0.35)!
          : const Color(0xFFFFD98A),
      glow = warm != null && bright != null
          ? Color.lerp(warm, bright, 0.55)!
          : EmberColors.ember,
      super(repaint: t);

  void _flame(
    Canvas canvas,
    Size s,
    double phase,
    double w,
    double h,
    Color color,
    double a,
  ) {
    final time = t.value * math.pi * 2;
    final sway = math.sin(time * 2 + phase) * s.width * 0.06;
    final lick = 1.0 + math.sin(time * 3 + phase * 2) * 0.12;
    final baseY = s.height;
    final cx = s.width / 2 + sway * 0.4;
    final path = Path()
      ..moveTo(cx - w / 2, baseY)
      ..quadraticBezierTo(
        cx - w * 0.55,
        baseY - h * 0.45 * lick,
        cx + sway,
        baseY - h * lick,
      )
      ..quadraticBezierTo(
        cx + w * 0.55,
        baseY - h * 0.45 * lick,
        cx + w / 2,
        baseY,
      )
      ..close();
    _p.color = color.withValues(alpha: a);
    canvas.drawPath(path, _p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Ground glow.
    _p.color = glow.withValues(
      alpha: 0.18 + 0.06 * math.sin(t.value * math.pi * 4),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.98),
        width: size.width * 1.9,
        height: size.height * 0.3,
      ),
      _p,
    );
    // Logs.
    _p.color = const Color(0xFF3A2418);
    canvas.save();
    canvas.translate(size.width / 2, size.height * 0.95);
    canvas.rotate(0.35);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: size.width * 0.9,
          height: 5,
        ),
        const Radius.circular(2),
      ),
      _p,
    );
    canvas.rotate(-0.7);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: size.width * 0.9,
          height: 5,
        ),
        const Radius.circular(2),
      ),
      _p,
    );
    canvas.restore();
    // Flame layers: deep red -> ember -> hot gold core.
    _flame(
      canvas,
      size,
      0.0,
      size.width * 0.72,
      size.height * 0.78,
      outer,
      0.9,
    );
    _flame(canvas, size, 1.6, size.width * 0.5, size.height * 0.6, mid, 0.95);
    _flame(canvas, size, 3.1, size.width * 0.28, size.height * 0.4, core, 1.0);
  }

  @override
  bool shouldRepaint(covariant _CampFirePainter old) =>
      old.t != t ||
      old.outer != outer ||
      old.mid != mid ||
      old.core != core ||
      old.glow != glow;
}

// ---------------------------------------------------------------------------
// THE DEALT HAND — staggered entrance for choice cards (boon / keystone).
// ---------------------------------------------------------------------------

/// One choice card dealt onto the table: a short fade + 14px rise, staggered
/// by [index] so a hand of three lands card-by-card instead of popping in as
/// a finished wall. One-shot on mount; the settled state is the identity
/// (Opacity 1.0 lays down no layer, the translate is zero), so an idle
/// choice screen costs nothing extra per frame.
///
/// Reduce-motion renders the child immediately — the deal is flavour, not
/// information. Semantics are always included, so a screen reader hears the
/// full hand on arrival rather than card-by-card.
///
/// Timing: 300ms per card + 90ms stagger; the third card settles at 480ms,
/// safely under the 700ms the widget tests pump before tapping.
class DealtIn extends StatefulWidget {
  final int index;
  final Widget child;
  const DealtIn({super.key, required this.index, required this.child});

  @override
  State<DealtIn> createState() => _DealtInState();
}

class _DealtInState extends State<DealtIn> with SingleTickerProviderStateMixin {
  static const int _cardMs = 300;
  static const int _staggerMs = 90;

  late final AnimationController _t;
  late final Animation<double> _a;

  @override
  void initState() {
    super.initState();
    final delay = widget.index * _staggerMs;
    _t = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _cardMs + delay),
    );
    // The stagger lives INSIDE the curve (an Interval), not in a Timer —
    // no cancellation bookkeeping, and a disposed card mid-deal is safe.
    _a = CurvedAnimation(
      parent: _t,
      curve: Interval(
        delay / (_cardMs + delay),
        1.0,
        curve: Curves.easeOutCubic,
      ),
    );
    if (Motion.instance.reduced) {
      _t.value = 1.0;
    } else {
      _t.forward();
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      // The card itself is built ONCE by the parent and handed down as
      // [child]; every deal frame is an opacity + matrix change only.
      child: widget.child,
      // Boundaries on BOTH sides of the animated pair (entrance_probe):
      // the outer one keeps deal dirt off the rest of the screen; the
      // inner one caches the card's own subtree in a layer, so each deal
      // frame re-composites a cached layer instead of repainting every
      // render object in the card (was 85 paints/frame screen-wide).
      builder: (context, child) => RepaintBoundary(
        child: Opacity(
          opacity: _a.value,
          // The hand must exist for accessibility from frame one.
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, (1.0 - _a.value) * 14),
            child: RepaintBoundary(child: child),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// THE KINDLED TALE — smolder-in reveal for flavour prose (rest hearth tale).
// ---------------------------------------------------------------------------

/// Reveals [child] like fire catching down a page: a paint-only alpha sweep
/// from top to bottom with a warm ember edge. The child is laid out in full
/// from frame one — no reflow, the tree and semantics always hold the whole
/// text (a screen reader, a test, or a paused frame never sees a partial
/// string). Once the sweep completes the mask is dropped entirely, so the
/// settled screen pays zero extra cost per frame.
///
/// Reduce-motion renders the child plainly, immediately.
class SmolderIn extends StatefulWidget {
  final Widget child;
  final Duration duration;
  const SmolderIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 900),
  });

  @override
  State<SmolderIn> createState() => _SmolderInState();
}

class _SmolderInState extends State<SmolderIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    if (Motion.instance.reduced) {
      _t.value = 1.0;
    } else {
      _t.forward();
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) {
        if (_t.isCompleted) return child!;
        // p runs past 1.0 so the trailing fade band clears the bottom edge.
        final p = Curves.easeInOut.transform(_t.value) * 1.25;
        // RepaintBoundary keeps the per-frame shader update inside the
        // tale's own layer (entrance_probe: un-bounded sweep repainted the
        // whole hollow at 104 paints/frame).
        return RepaintBoundary(child: _mask(p, child!));
      },
    );
  }

  Widget _mask(double p, Widget child) {
    return ShaderMask(
      blendMode: BlendMode.modulate,
      shaderCallback: (rect) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white,
          Colors.white,
          // The leading edge glows warm as the words catch.
          EmberColors.ember.withValues(alpha: 0.55),
          Colors.white.withValues(alpha: 0.0),
        ],
        stops: [
          0.0,
          (p - 0.18).clamp(0.0, 1.0),
          p.clamp(0.0, 1.0),
          (p + 0.10).clamp(0.0, 1.0),
        ],
      ).createShader(rect),
      child: child,
    );
  }
}

/// C1-02: a long-press / spoken explanation ("CHARGING 12 — DEAL 8 TO
/// BREAK"). It is help the player asked for, or is being taught, so it
/// never shrinks to fit one line the way a combat call-out squeezed into a
/// slot used to (5–7 sp on a 320 dp phone): it wraps, up to three lines, at
/// [fontSize] on an opaque pill, fading in and out over its [duration].
class HelpPill extends StatefulWidget {
  final String text;
  final Color color;
  final IconData? icon;
  final Duration duration;
  final VoidCallback onDone;
  const HelpPill({
    super.key,
    required this.text,
    required this.onDone,
    this.color = EmberColors.textPrimary,
    this.icon,
    this.duration = const Duration(milliseconds: 2000),
  });

  /// Comfortably over the 12 sp floor; wraps instead of shrinking.
  static const double fontSize = 13;
  static const int maxLines = 3;

  @override
  State<HelpPill> createState() => _HelpPillState();
}

class _HelpPillState extends State<HelpPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    builder: (context, child) {
      final f = _t.value;
      // Quick fade in, hold, fade out over the last 15% (a fade only, so it
      // is the same under Reduce Motion).
      final a = f < 0.06 ? f / 0.06 : (f > 0.85 ? (1 - f) / 0.15 : 1.0);
      return Opacity(opacity: a.clamp(0.0, 1.0), child: child);
    },
    child: Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: EmberColors.raised,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: EmberColors.line),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.icon != null) ...[
              Icon(
                widget.icon,
                size: HelpPill.fontSize + 3,
                color: widget.color,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                widget.text,
                maxLines: HelpPill.maxLines,
                softWrap: true,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextPop.styleFor(HelpPill.fontSize)
                    .copyWith(color: widget.color, height: 1.25),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}


// ---------------------------------------------------------------------------
// ImpactShockwave — crisp deterministic shockwave ring + directional spark
// burst painted at weapon/block contact. Zero per-frame allocations.
// ---------------------------------------------------------------------------
class ImpactShockwave extends StatefulWidget {
  final Color color;
  final int facing;
  final Duration duration;
  const ImpactShockwave({
    super.key,
    required this.color,
    this.facing = 1,
    this.duration = const Duration(milliseconds: 260),
  });

  @override
  State<ImpactShockwave> createState() => _ImpactShockwaveState();
}

class _ImpactShockwaveState extends State<ImpactShockwave>
    with SingleTickerProviderStateMixin {
  AnimationController? _t;

  @override
  void initState() {
    super.initState();
    if (!Motion.instance.reduced) {
      _t = AnimationController(
        vsync: this,
        duration: widget.duration,
      )..forward();
    }
  }

  @override
  void dispose() {
    _t?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    if (Motion.instance.reduced || t == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ImpactShockwavePainter(t, widget.color, widget.facing),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _ImpactShockwavePainter extends CustomPainter {
  final Animation<double> t;
  final Color color;
  final int facing;
  final Paint _p = Paint();
  _ImpactShockwavePainter(this.t, this.color, this.facing) : super(repaint: t);

  double _h(int i, int salt) {
    final v = math.sin(i * 193.7 + salt * 419.3) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final raw = t.value;
    if (raw >= 1.0) return;
    final f = Curves.easeOutCubic.transform(raw);
    final fade = (1.0 - raw).clamp(0.0, 1.0);
    final c = Offset(size.width * 0.50, size.height * 0.50);
    final maxR = size.shortestSide * 0.46;

    // Hot outer ring.
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = (3.0 * fade).clamp(0.6, 3.0)
      ..color = color.withValues(alpha: 0.72 * fade);
    canvas.drawCircle(c, maxR * (0.18 + 0.82 * f), _p);

    // Inner bright core flash ring.
    if (raw < 0.55) {
      final kf = 1.0 - (raw / 0.55);
      _p
        ..strokeWidth = (2.0 * kf).clamp(0.5, 2.0)
        ..color = Colors.white.withValues(alpha: 0.78 * kf);
      canvas.drawCircle(c, maxR * (0.10 + 0.52 * f), _p);
    }

    // Directional forged sparks spraying away from the blow.
    _p
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final spread = (_h(i, 1) - 0.5) * 1.9;
      final baseAng = facing >= 0 ? 0.0 : math.pi;
      final ang = baseAng + spread;
      final r0 = maxR * (0.16 + 0.48 * f + _h(i, 2) * 0.14);
      final r1 = r0 + (7.0 + _h(i, 3) * 10.0) * fade;
      _p
        ..strokeWidth = (1.8 * fade).clamp(0.6, 1.8)
        ..color = Color.lerp(Colors.white, color, 0.55)!
            .withValues(alpha: 0.85 * fade);
      canvas.drawLine(
        Offset(c.dx + math.cos(ang) * r0, c.dy + math.sin(ang) * r0),
        Offset(c.dx + math.cos(ang) * r1, c.dy + math.sin(ang) * r1),
        _p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ImpactShockwavePainter old) => false;
}

/// Dust kicked off the floor and grit shaken from the ceiling when something
/// heavy lands. One painter, one short clock, nothing under Reduce Motion.
class FloorDust extends StatefulWidget {
  const FloorDust({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<FloorDust> createState() => _FloorDustState();
}

class _FloorDustState extends State<FloorDust>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t;

  @override
  void initState() {
    super.initState();
    _t = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onDone();
      });
    if (Motion.instance.reduced) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDone();
      });
    } else {
      _t.forward();
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Motion.instance.reduced
      ? const SizedBox.shrink()
      : IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(painter: _FloorDustPainter(_t)),
          ),
        );
}

class _FloorDustPainter extends CustomPainter {
  _FloorDustPainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final f = Curves.easeOutCubic.transform(t.value);
    final fade = 1 - t.value;
    final p = Paint();
    // Square puffs, in keeping with the pixel bodies.
    for (var i = 0; i < 14; i++) {
      final side = i.isEven ? 1.0 : -1.0;
      final r = ((i * 37) % 11) / 11;
      final x = size.width * .5 + side * size.width * (.10 + (.22 + r * .34) * f);
      final y = size.height * (.97 - r * .13 * f);
      final d = 3.0 + r * 4 * f + 2;
      p.color = const Color(0xFFB59A86).withValues(alpha: .55 * fade);
      canvas.drawRect(
        Rect.fromCenter(center: Offset(x, y), width: d, height: d),
        p,
      );
    }
    for (var i = 0; i < 9; i++) {
      final r = ((i * 53) % 17) / 17;
      p.color = const Color(0xFF8A7466).withValues(alpha: .7 * fade);
      canvas.drawRect(
        Rect.fromLTWH(
          size.width * (.05 + r * .9),
          size.height * (-.35 + t.value * t.value * (1.1 + r * .3)),
          2,
          3,
        ),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_FloorDustPainter old) => old.t != t;
}
