// lib/ui/logo.dart — the EMBERDELVE logotype, drawn (not a plain Text):
// stacked render passes over the display face — a soft ember glow bloom, a
// charred top / molten bottom vertical gradient fill (the global
// warm-from-below lighting rule), a crisp charcoal outline, and rising spark
// pinpricks across the letterforms. No image assets involved.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'motion.dart';
import 'theme.dart';

class EmberLogotype extends StatefulWidget {
  final String text;
  final double fontSize;
  const EmberLogotype(this.text, {super.key, this.fontSize = 44});

  @override
  State<EmberLogotype> createState() => _EmberLogotypeState();
}

class _EmberLogotypeState extends State<EmberLogotype>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void initState() {
    super.initState();
    // Reduce motion (2026-09-01 stillness audit): the glow breath and the
    // rising sparks are pure decoration. Under reduce the ticker stops and
    // the painter holds a mid-breath frame with no sparks — the logotype
    // itself (bloom, outline, gradient fill) stays exactly as designed.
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
    // PERF: the clock drives the painter directly. As an AnimatedBuilder this
    // was a setState 60x/s, and because the title screen lives in a scroll
    // view that forced a relayout of the whole screen every frame.
    // v0.63.0 The Fitted Name: the fit happens INSIDE the painter (which
    // knows its real width at paint time) — a LayoutBuilder here breaks the
    // title's IntrinsicHeight ("LayoutBuilder does not support returning
    // intrinsic dimensions"). The reserved HEIGHT stays at the requested
    // size — the title's vertical rhythm never shifts.
    return RepaintBoundary(
      child: CustomPaint(
        painter: _LogotypePainter(
          widget.text,
          widget.fontSize,
          _t,
          still: Motion.instance.reduced,
        ),
        size: Size(double.infinity, widget.fontSize * 1.5),
      ),
    );
  }
}

/// Laid-out text passes are cached: laying out the logotype five times per
/// frame (once per render pass) was the single most expensive thing on the
/// title screen. Keyed by everything that changes the layout; the animated
/// glow pass is quantised into [_glowSteps] buckets so it hits the cache too.
final Map<String, TextPainter> _tpCache = {};
const int _glowSteps = 24;

/// v0.63.0 The Fitted Name: the largest fontSize (capped at [requested])
/// at which [text] in the logotype style fits [maxWidth]. Unbounded widths
/// keep the requested size. Pure and layout-only — exposed for tests.
final Map<String, double> _probeWidthCache = {};

double fittedLogoFontSize(String text, double requested, double maxWidth) {
  if (!maxWidth.isFinite || maxWidth <= 0) return requested;
  final width = _probeWidthCache.putIfAbsent('$text|$requested', () {
    final probe = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Cinzel',
          fontSize: requested,
          fontWeight: FontWeight.w900,
          letterSpacing: requested * 0.06,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    return probe.width;
  });
  if (width <= maxWidth) return requested;
  return requested * maxWidth / width;
}

class _LogotypePainter extends CustomPainter {
  final String text;
  final double fontSize;
  final Animation<double> clock;

  /// Reduce motion: hold a mid-breath glow and skip the spark pass.
  final bool still;
  _LogotypePainter(this.text, this.fontSize, this.clock, {this.still = false})
    : effectiveFontSize = fontSize,
      super(repaint: clock);

  double get time => clock.value;

  /// v0.63.0 The Fitted Name: the size actually painted with — [fontSize]
  /// scaled down (never up) to the width paint() was given. Recomputed at
  /// the top of every paint; exposed for tests.
  double effectiveFontSize;

  TextPainter _tp(String cacheKey, TextStyle Function() style) {
    final key = '$text|$effectiveFontSize|$cacheKey';
    final hit = _tpCache[key];
    if (hit != null) return hit;
    final tp = TextPainter(
      text: TextSpan(text: text, style: style()),
      textDirection: TextDirection.ltr,
    )..layout();
    if (_tpCache.length > 64) _tpCache.clear();
    return _tpCache[key] = tp;
  }

  TextStyle _base({Paint? foreground, Color? color}) => TextStyle(
    fontFamily: 'Cinzel',
    fontSize: effectiveFontSize,
    fontWeight: FontWeight.w900,
    letterSpacing: effectiveFontSize * 0.06,
    foreground: foreground,
    color: foreground == null ? color : null,
  );

  double _h(int i, int salt) {
    final v = math.sin(i * 127.1 + salt * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // v0.63.0 The Fitted Name: fit to the width actually given, once per
    // paint (the probe measure is cached per text|requested pair).
    effectiveFontSize = fittedLogoFontSize(text, fontSize, size.width);
    final rawPulse = still ? 0.5 : 0.5 + 0.5 * math.sin(time * math.pi * 2);
    // Quantised so the blurred glow pass is cacheable. 1/24 of the pulse is
    // an alpha step of 0.005 and a blur step of 0.09px at fontSize 44 —
    // below the visible threshold.
    final pulseStep = (rawPulse * _glowSteps).round();
    final pulse = pulseStep / _glowSteps;
    final probe = _tp('probe', () => _base(color: Colors.white));
    final origin = Offset(
      (size.width - probe.width) / 2,
      (size.height - probe.height) / 2,
    );
    final rect = origin & Size(probe.width, probe.height);

    // 1. Bloom: two blurred glow passes, breathing slightly.
    _tp('glowBig$pulseStep', () {
      final glowBig = Paint()
        ..color = EmberColors.ember.withValues(alpha: 0.30 + 0.12 * pulse)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          effectiveFontSize * (0.34 + 0.05 * pulse),
        );
      return _base(foreground: glowBig);
    }).paint(canvas, origin);
    _tp('glowTight', () {
      final glowTight = Paint()
        ..color = const Color(0xFFFFB65C).withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          effectiveFontSize * 0.10,
        );
      return _base(foreground: glowTight);
    }).paint(canvas, origin);

    // 2. Charcoal outline grounds the letterforms.
    _tp('outline', () {
      final outline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.5, effectiveFontSize * 0.07)
        ..color = const Color(0xFF17110A);
      return _base(foreground: outline);
    }).paint(canvas, origin);

    // 3. Fill: charred top -> molten bottom (warm-from-below).
    _tp('fill${rect.top.round()}x${rect.height.round()}', () {
      final fill = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF6E6258), // ash top
            Color(0xFFEDE6DA),
            Color(0xFFFFC46B),
            Color(0xFFF08A2C), // ember base
          ],
          stops: [0.0, 0.42, 0.72, 1.0],
        ).createShader(rect);
      return _base(foreground: fill);
    }).paint(canvas, origin);

    // 4. Spark pinpricks drifting up through the letters. Pure motion —
    // omitted entirely under reduce (EmberDrift rule: absence is calmer
    // than a freeze-frame of things mid-flight).
    if (still) return;
    final spark = Paint();
    for (var i = 0; i < 14; i++) {
      final f = (time * (0.5 + _h(i, 1) * 0.8) + _h(i, 2)) % 1.0;
      final x = rect.left + rect.width * _h(i, 3);
      final y = rect.bottom - rect.height * f * 1.15;
      final a = ((1.0 - f) * 0.8).clamp(0.0, 1.0);
      spark.color = const Color(0xFFFFD98A).withValues(alpha: a);
      canvas.drawCircle(Offset(x, y), 1.0 + _h(i, 4) * 1.4, spark);
    }
  }

  @override
  bool shouldRepaint(covariant _LogotypePainter old) =>
      old.clock != clock ||
      old.text != text ||
      old.fontSize != fontSize ||
      old.still != still;
}
