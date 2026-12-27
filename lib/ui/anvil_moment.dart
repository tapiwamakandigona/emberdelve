// lib/ui/anvil_moment.dart — the hammer falls and the die changes.
//
// Forging and tempering used to be a button press and a new screen. This is
// the second in between: the old die on the anvil, one blow, the new die in a
// burst of sparks. A tap skips it. The caller skips it under Reduce Motion.
import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../audio/audio_service.dart';
import 'haptics.dart';
import 'theme.dart';

class AnvilMoment extends StatefulWidget {
  const AnvilMoment({
    super.key,
    required this.before,
    required this.after,
    required this.onDone,
  });

  /// The die as it goes on the anvil, and as it comes off.
  final Widget before, after;
  final VoidCallback onDone;

  /// When the hammer lands, as a share of the whole beat.
  static const strike = .42;
  static const time = Duration(milliseconds: 1050);

  @override
  State<AnvilMoment> createState() => _AnvilMomentState();
}

class _AnvilMomentState extends State<AnvilMoment>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: AnvilMoment.time,
  );
  bool _struck = false, _done = false;

  @override
  void initState() {
    super.initState();
    _t
      ..addListener(() {
        if (_struck || _t.value < AnvilMoment.strike) return;
        _struck = true;
        AudioService.instance?.playSfx('forge');
        Haptics.medium();
      })
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _finish();
      })
      ..forward();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey('anvil-moment'),
    behavior: HitTestBehavior.opaque,
    onTap: _finish,
    child: ColoredBox(
      color: const Color(0xD90B0710),
      child: Center(
        child: SizedBox(
          width: 240,
          height: 260,
          child: AnimatedBuilder(
            animation: _t,
            builder: (context, _) {
              final v = _t.value;
              final after = v >= AnvilMoment.strike;
              final since = ((v - AnvilMoment.strike) / .2).clamp(0.0, 1.0);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _AnvilPainter(v)),
                  ),
                  // The die sits on the anvil's face, squashed by the blow.
                  Positioned(
                    left: 86,
                    top: 92,
                    width: 68,
                    height: 84,
                    child: Transform.scale(
                      alignment: Alignment.bottomCenter,
                      scaleX: after ? 1 + .22 * (1 - since) : 1,
                      scaleY: after ? 1 - .30 * (1 - since) : 1,
                      child: FittedBox(
                        child: after ? widget.after : widget.before,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(painter: _HammerPainter(v)),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _AnvilPainter extends CustomPainter {
  _AnvilPainter(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    final heat = v < AnvilMoment.strike
        ? .25
        : (1 - (v - AnvilMoment.strike) / (1 - AnvilMoment.strike));
    const face = Offset(120, 172);
    canvas.drawCircle(
      face,
      110,
      Paint()
        ..shader = RadialGradient(
          colors: [
            EmberColors.ember.withValues(alpha: .10 + .45 * heat),
            EmberColors.ember.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: face, radius: 110)),
    );
    // Horn to the left, square heel to the right, waist, foot.
    final anvil = Path()
      ..moveTo(22, 176)
      ..quadraticBezierTo(46, 170, 66, 170)
      ..lineTo(192, 170)
      ..lineTo(192, 190)
      ..lineTo(158, 198)
      ..quadraticBezierTo(146, 212, 156, 226)
      ..lineTo(176, 236)
      ..lineTo(176, 248)
      ..lineTo(64, 248)
      ..lineTo(64, 236)
      ..lineTo(84, 226)
      ..quadraticBezierTo(94, 212, 82, 198)
      ..quadraticBezierTo(44, 194, 22, 176)
      ..close();
    canvas.drawPath(
      anvil,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF6B6474), Color(0xFF2B2433)],
        ).createShader(const Rect.fromLTRB(22, 170, 192, 248)),
    );
    canvas.drawLine(
      const Offset(62, 171),
      const Offset(191, 171),
      Paint()
        ..strokeWidth = 2.4
        ..color = Color.lerp(const Color(0xFFA79DAE), EmberColors.gold, heat)!,
    );
  }

  @override
  bool shouldRepaint(_AnvilPainter old) => old.v != v;
}

class _HammerPainter extends CustomPainter {
  _HammerPainter(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    const s = AnvilMoment.strike;
    // Lift, hang, fall, then a short bounce and away.
    final double lift;
    if (v < s * .7) {
      lift = Curves.easeOut.transform(v / (s * .7));
    } else if (v < s) {
      lift = 1 - Curves.easeInCubic.transform((v - s * .7) / (s * .3));
    } else {
      lift = .32 * Curves.easeOut.transform(((v - s) / .3).clamp(0.0, 1.0));
    }
    final fade = v < .72 ? 1.0 : (1 - (v - .72) / .18).clamp(0.0, 1.0);
    if (fade > 0) {
      canvas
        ..save()
        ..translate(226, 150)
        ..rotate(lift * .95);
      final wood = Paint()..color = const Color(0xFF6A4A32).withValues(alpha: fade);
      final iron = Paint()..color = const Color(0xFF8E8796).withValues(alpha: fade);
      final edge = Paint()..color = const Color(0xFFC9C1CF).withValues(alpha: fade);
      canvas
        ..drawRect(const Rect.fromLTRB(-92, -62, 0, -52), wood)
        ..drawRect(const Rect.fromLTRB(-124, -84, -88, -40), iron)
        ..drawRect(const Rect.fromLTRB(-124, -46, -88, -40), edge)
        ..restore();
    }
    if (v < s) return;
    final f = (v - s) / (1 - s);
    final p = Paint();
    if (f < .16) {
      p.color = Colors.white.withValues(alpha: .8 * (1 - f / .16));
      canvas.drawCircle(const Offset(120, 116), 20 + 240 * f, p);
    }
    for (var i = 0; i < 26; i++) {
      final a = -math.pi * (.08 + .84 * ((i * .618) % 1));
      final speed = 70 + 95 * ((i * .37) % 1);
      final at = Offset(
        120 + math.cos(a) * speed * f * 1.3,
        150 + math.sin(a) * speed * f * 1.3 + 150 * f * f,
      );
      p.color = Color.lerp(
        const Color(0xFFFFF0C2),
        EmberColors.ember,
        f,
      )!.withValues(alpha: (1 - f).clamp(0.0, 1.0));
      final d = 2.0 + (i % 3);
      canvas.drawRect(Rect.fromCenter(center: at, width: d, height: d), p);
    }
  }

  @override
  bool shouldRepaint(_HammerPainter old) => old.v != v;
}
