part of '../../screens.dart';

/// One skyline per encounter, drawn into the cached stage. The foreground
/// sprites, callouts and hit flashes remain on their existing layers.
void _paintSunkenCity(Canvas c, Size size, int variant, bool boss, bool elite) {
  final w = size.width, h = size.height;
  if (w < 1 || h < 1) return;
  final edge = h * .58;
  final fire = boss
      ? const Color(0xffff6648)
      : elite
      ? const Color(0xffffbb58)
      : const [
          Color(0xffe99358),
          Color(0xff85cfca),
          Color(0xffc0a0ee),
        ][variant % 3];
  final p = Paint();
  final sun = Offset(w * .5, edge * .52);
  final radius = math.min(edge * .33, w * .15);
  final sky = Rect.fromLTWH(0, 0, w, edge);
  c.save();
  c.clipRect(sky);
  c.drawRect(
    sky,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xff130f23),
          Color.lerp(const Color(0xff22192d), fire, .27)!,
          fire.withValues(alpha: .57),
        ],
      ).createShader(sky),
  );
  final glow = Rect.fromCircle(center: sun, radius: radius * 2.5);
  c.drawCircle(
    sun,
    radius * 2.5,
    Paint()
      ..shader = RadialGradient(
        colors: [fire.withValues(alpha: .75), fire.withValues(alpha: 0)],
      ).createShader(glow),
  );
  c.drawCircle(sun, radius, p..color = fire.withValues(alpha: .85));
  c.drawCircle(
    sun + Offset(-radius * .18, -radius * .18),
    radius * .93,
    p..color = const Color(0xff251b30),
  );
  for (int n = 0; n < 39; n++) {
    final x = (n * 73 + variant * 7) % 101 * w / 101,
        y = (n * 29) % 53 * edge / 90;
    c.drawCircle(
      Offset(x, y),
      n % 4 == 0 ? 1 : .5,
      p..color = const Color(0x99ffdfae),
    );
  }
  for (int tier = 0; tier < 2; tier++) {
    final count = tier == 0 ? 23 : 15;
    final span = w / count;
    final stone = tier == 0 ? const Color(0xff392735) : const Color(0xff191423);
    for (int i = 0; i < count; i++) {
      final x = span * (i + .5);
      final rise = ((i * 17 + variant * 11 + tier * 3) % 13) / 13;
      final height =
          edge *
          (.09 + rise * .32 + (x / w - .5).abs() * .66) *
          (tier == 0 ? 1 : .74);
      final y = edge - height;
      final tower = Path()
        ..moveTo(x - span * .56, edge)
        ..lineTo(x - span * .56, y + height * .27)
        ..lineTo(x - span * .22, y + height * .27)
        ..lineTo(x, y)
        ..lineTo(x + span * .23, y + height * .27)
        ..lineTo(x + span * .54, y + height * .27)
        ..lineTo(x + span * .54, edge)
        ..close();
      c.drawPath(tower, p..color = stone);
      if (height > 22) {
        for (final offset in [-.12, .12]) {
          final at = x + span * offset;
          c.drawLine(
            Offset(at, y + height * .41),
            Offset(at, y + height * .56),
            p
              ..color = fire.withValues(alpha: tier == 0 ? .35 : .8)
              ..strokeWidth = 1.2,
          );
        }
      }
    }
  }
  c.restore();
}

/// A dial turns into focus around the eclipsed sun as a die is lifted.
class _Orrery extends CustomPainter {
  const _Orrery(this.amount);
  final double amount;
  @override
  void paint(Canvas canvas, Size size) {
    if (amount <= 0) return;
    final radius = math.min(size.height * .58 * .33, size.width * .15);
    canvas.translate(size.width * .5, size.height * .58 * .52);
    canvas.rotate((amount - 1) * .55);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xffffdc91).withValues(alpha: .82 * amount);
    for (int i = 0; i < 12; i++) {
      canvas.rotate(math.pi / 6);
      final r = radius * (1.38 - .19 * amount);
      canvas.drawLine(Offset(0, r), Offset(0, r + (i.isEven ? 5 : 2)), paint);
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r),
        .03,
        .46,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Orrery old) => old.amount != amount;
}
