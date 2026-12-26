part of '../screens.dart';

/// Cut-metal silhouettes inset into the keystone's six facets.
class _Insignia extends CustomPainter {
  const _Insignia(this.id);
  final String id;
  @override
  void paint(Canvas c, Size size) {
    final tint = switch (id) {
      'twin_bellows' => const Color(0xffff8c50),
      'living_bastion' => const Color(0xff80e7d3),
      'ashen_edge' => const Color(0xff9cbfff),
      _ => const Color(0xffffd276),
    };
    const ink = Color(0xff211727);
    final light = Color.lerp(tint, Colors.white, .6)!;
    final dark = Color.lerp(tint, ink, .49)!;
    c.save();
    c.scale(size.width / 64, size.height / 64);
    c.translate(32, 32);
    final p = Paint();
    void metal(List<double> pts, Color col) {
      final path = Path()..moveTo(pts[0], pts[1]);
      for (int i = 2; i < pts.length; i += 2) {
        path.lineTo(pts[i], pts[i + 1]);
      }
      c.drawPath(
        path..close(),
        p
          ..style = PaintingStyle.fill
          ..color = col,
      );
    }

    final jewel = Path();
    for (int i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      final x = 30 * math.sin(a), y = 30 * math.cos(a);
      if (i == 0) {
        jewel.moveTo(x, y);
      } else {
        jewel.lineTo(x, y);
      }
    }
    jewel.close();
    c.drawPath(
      jewel,
      Paint()
        ..shader = RadialGradient(
          colors: [dark, ink],
        ).createShader(const Rect.fromLTWH(-30, -30, 60, 60)),
    );
    c.drawPath(
      jewel,
      p
        ..color = dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    for (final side in [-1.0, 1.0]) {
      c.save();
      c.scale(side, 1);
      final face = side > 0 ? tint : light;
      if (id == 'twin_bellows') {
        metal([1, 16, 6, 4, 4, -7, 12, 0, 13, -12, 20, 3, 15, 14, 8, 18], face);
        metal([5, 15, 12, 6, 16, 3, 13, 13], dark);
        metal([0, 3, 4, -13, 0, -22], face);
      } else if (id == 'living_bastion') {
        metal([0, -20, 18, -13, 14, 7, 0, 22], face);
        metal([0, -15, 14, -10, 10, 5, 0, 16], ink);
        metal([0, -9, 7, -1, 0, 11], face);
      } else if (id == 'crown_of_twelve') {
        metal([0, -18, 10, -3, 20, -12, 13, 9, 0, 9], face);
        metal([0, 12, 13, 12, 11, 16, 0, 16], face);
        metal([0, -5, 4, 1, 0, 6], dark);
      } else {
        metal([0, -23, 6, -13, 4, 7, 0, 10], face);
        metal([0, 5, 17, 1, 12, 8, 0, 10], dark);
        metal([0, 10, 2, 10, 3, 20, 0, 22], face);
        metal([8, -5, 16, -12, 12, -3], face);
      }
      c.restore();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Insignia old) => old.id != id;
}

/// The memorial in Ember Warden's Rest. The shield and its owner's helmet
/// share a shaft of cold light. Only the drifting fireflies are animated.
class _WardenMemorial extends CustomPainter {
  const _WardenMemorial(this.phase);
  final double phase;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 300, size.height / 140);
    const steel = Color(0xff78a2b0),
        gold = Color(0xfff2b665),
        ink = Color(0xff141324),
        deep = Color(0xff334059);
    final p = Paint();
    void poly(List<double> v, Color color) {
      final path = Path()..moveTo(v[0], v[1]);
      for (int i = 2; i < v.length; i += 2) {
        path.lineTo(v[i], v[i + 1]);
      }
      c.drawPath(
        path..close(),
        p
          ..color = color
          ..style = PaintingStyle.fill,
      );
    }

    void line(
      double x,
      double y,
      double x2,
      double y2,
      Color color, [
      double width = 1,
    ]) {
      c.drawLine(
        Offset(x, y),
        Offset(x2, y2),
        p
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );
    }

    c.drawRect(
      const Rect.fromLTWH(0, 0, 300, 140),
      Paint()
        ..shader = const RadialGradient(
          radius: .59,
          colors: [Color(0xff69849a), Color(0xff302d47), Color(0x00141628)],
        ).createShader(const Rect.fromLTWH(0, -70, 300, 260)),
    );
    for (final i in [29, 54, 215, 245]) {
      final x = i.toDouble();
      poly([x, 121, x + 4, 0, x + 19, 0, x + 22, 121], ink);
      line(x + 7, 0, x + 5, 103, deep, 2);
    }
    poly([125, 0, 182, 0, 129, 120, 44, 120], const Color(0x197eeeff));
    poly([0, 134, 53, 105, 103, 110, 161, 96, 266, 104, 300, 137], ink);
    poly([
      67,
      118,
      105,
      87,
      123,
      50,
      166,
      68,
      172,
      117,
    ], const Color(0xff742f35));
    poly([82, 117, 135, 64, 177, 81, 207, 121], deep);
    poly([87, 119, 121, 86, 129, 107, 167, 119], ink);
    poly([106, 92, 116, 65, 137, 56, 149, 76, 129, 89], steel);
    poly([108, 90, 122, 71, 145, 71, 128, 84], deep);
    // Warden, head bowed.
    poly([111, 47, 119, 31, 143, 29, 154, 42, 148, 62, 125, 76], ink);
    poly([110, 45, 118, 30, 140, 25, 153, 36, 149, 47, 126, 57], steel);
    poly([111, 45, 120, 33, 137, 28, 125, 43], const Color(0xffc5dddb));
    poly([126, 57, 135, 32, 151, 36, 149, 47], deep);
    poly([113, 51, 128, 62, 147, 53, 143, 64, 126, 73], steel);
    line(118, 47, 128, 55, gold, 2);
    line(128, 55, 150, 45, gold, 2);
    for (int i = 0; i < 4; i++) {
      line(129 + i * 3, 62 - i * 1.3, 128 + i * 3, 68 - i * 1.3, ink, 1.5);
    }
    // Sun shield.
    poly([158, 62, 187, 47, 219, 60, 217, 95, 194, 124, 164, 104], gold);
    poly([161, 64, 187, 51, 215, 62, 213, 94, 193, 119, 167, 102], ink);
    poly([165, 66, 187, 55, 191, 113, 170, 99], deep);
    poly([
      187,
      60,
      194,
      80,
      211,
      81,
      195,
      88,
      193,
      111,
      186,
      89,
      170,
      86,
      185,
      81,
    ], gold);
    c.drawCircle(const Offset(190, 84), 8, p..color = ink);
    c.drawCircle(const Offset(190, 84), 5, p..color = gold);
    line(98, 43, 76, 116, steel, 5);
    line(97, 45, 75, 114, Colors.white, 1);
    line(98, 42, 104, 24, ink, 5);
    line(83, 38, 111, 47, gold, 4);
    for (int i = 0; i < 27; i++) {
      final x = 32.0 + (i * 47) % 238, y = 124.0 - (i * 31) % 117;
      c.drawCircle(
        Offset(x + math.sin(phase + i) * 3, y - phase * 13),
        i % 3 == 0 ? 1.6 : .8,
        p..color = gold.withValues(alpha: .3 + .6 * phase),
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_WardenMemorial old) => phase != old.phase;
}
