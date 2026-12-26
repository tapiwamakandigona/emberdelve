import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A cut-paper reliquary. The two halves share a centre seam like leaded glass.
class Belfry extends CustomPainter {
  const Belfry(this.figure, this.pulse);
  final int figure;
  final double pulse;
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final p = Paint();
    const ink = Color(0xff100e1e),
        brass = Color(0xffdda45c),
        ivory = Color(0xffffedbb);
    final light = [
      const Color(0xff72ebcb),
      const Color(0xffff814b),
      const Color(0xffffbb44),
      const Color(0xffe78fef),
    ][figure];
    final tint = Color.lerp(ink, light, .31)!;
    final center = Offset(w / 2, h * .46);
    c.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [light.withValues(alpha: .55), tint, ink],
          radius: .98,
        ).createShader(Rect.fromCircle(center: center, radius: h * .65)),
    );
    c.translate(center.dx, center.dy);
    c.scale(h / 180);
    void line(
      double x,
      double y,
      double a,
      double b,
      Color col, [
      double width = 1,
    ]) {
      c.drawLine(
        Offset(x, y),
        Offset(a, b),
        p
          ..color = col
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );
    }

    void disc(double r, Color col, [double width = 0]) {
      c.drawCircle(
        Offset.zero,
        r,
        p
          ..style = width == 0 ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = width
          ..color = col,
      );
    }

    void poly(List<double> v, Color col) {
      final path = Path()..moveTo(v[0], v[1]);
      for (int i = 2; i < v.length; i += 2) {
        path.lineTo(v[i], v[i + 1]);
      }
      c.drawPath(
        path..close(),
        p
          ..style = PaintingStyle.fill
          ..color = col,
      );
    }

    for (final sign in [-1.0, 1.0]) {
      c.save();
      c.scale(sign, 1);
      for (int i = 0; i < 6; i++) {
        final x = 94.0 + 31 * i;
        final y = -35.0 + (i % 3) * 18;
        poly([x, 105, x, y, x + 9, y - 33, x + 18, y, x + 18, 105], ink);
        line(x + 7, y + 3, x + 7, y + 26, light, 2);
        line(x + 11, y + 3, x + 11, y + 26, tint, 2);
        line(x - 3, 90, x - 3, -90, brass.withValues(alpha: .3));
      }
      for (int i = 0; i < 11; i++) {
        final x = 16.0 + (i * 53) % 154, y = 78.0 - (i * 31) % 140;
        line(x, y, x + 2, y - 4, brass, 1.4);
      }
      c.restore();
    }
    disc(68 + 12 * pulse, light.withValues(alpha: .55), 1);
    disc(62, ink, 4);
    disc(60, brass, 1);
    for (int i = 0; i < 32; i++) {
      c.rotate(math.pi / 16);
      line(0, 54, 0, i.isEven ? 73 : 62, brass, i.isEven ? 1.4 : .6);
    }
    disc(49, light.withValues(alpha: .65));
    disc(46, tint);
    c.translate(0, -6 * pulse);
    c.rotate(pulse * .09);
    for (final sign in [-1.0, 1.0]) {
      c.save();
      c.scale(sign, 1);
      if (figure == 0) {
        poly([
          0,
          0,
          51,
          -44,
          87,
          -51,
          73,
          -6,
          50,
          8,
          66,
          23,
          38,
          62,
          8,
          29,
        ], ink);
        poly([12, 0, 79, -45, 57, -8, 27, 4], light);
        poly([18, 11, 55, 19, 39, 48], tint);
        poly([30, -8, 54, -25, 47, -10], ink);
        line(0, 0, 72, -24, brass);
        line(3, -9, 23, -39, ink, 3);
        poly([0, -22, 13, -9, 0, 42], ink);
      } else {
        poly([0, -34, 26, -19, 34, 4, 62, 20, 89, 98, 0, 100], ink);
        poly([18, 6, 54, 22, 72, 76, 34, 46], tint);
        poly([22, 4, 56, 17, 67, 38, 48, 24], brass);
        poly([4, 29, 47, 69, 17, 53], tint);
        line(25, 11, 8, 52, brass, 2);
        line(8, 52, 0, 62, brass, 2);
        if (figure == 2) {
          poly([0, -18, 0, -57, 11, -36, 35, -60, 23, -16], brass);
          poly([4, -23, 24, -44, 18, -23], ink);
        } else if (figure == 3) {
          poly([16, -21, 53, -58, 41, -13, 78, 15, 35, 3], ink);
          poly([23, -21, 47, -45, 35, -14], light);
          for (int i = 0; i < 4; i++) {
            line(18 + i * 5, -11, 33 + i * 8, 59, light.withValues(alpha: .5));
          }
        } else {
          poly([0, -52, 23, -23, 30, 0, 0, -11], ink);
          line(0, -50, 24, -14, brass, 2);
          line(52, -31, 52, 78, brass, 3);
          poly([52, -51, 63, -30, 52, -21, 41, -30], light);
        }
        poly([0, -19, 19, -16, 15, 7, 0, 24], brass);
        poly([0, -14, 17, -10, 7, 6, 0, 15], ink);
      }
      poly([3, -3, 14, -7, 10, 0, 4, 1], ivory);
      line(4, -3, 11, -4, light, 2);
      c.restore();
    }
    if (pulse > 0) disc(25 * pulse, ivory.withValues(alpha: pulse * .72));
  }

  @override
  bool shouldRepaint(Belfry old) => figure != old.figure || pulse != old.pulse;
}
