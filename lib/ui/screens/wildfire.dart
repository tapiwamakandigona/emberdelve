part of '../screens.dart';

Spark _identity(GameController c) => signature(
  c.sim?.run?['character'] as String? ?? defaultCharacter,
  const [],
);

class _WildChoice extends StatelessWidget {
  const _WildChoice(this.c, this.on, this.change);
  final GameController c;
  final bool on;
  final ValueChanged<bool> change;
  @override
  Widget build(BuildContext context) {
    final skill = _identity(c);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              on ? const Color(0xff71321d) : EmberColors.raised,
              EmberColors.bg,
            ],
          ),
          border: Border.all(color: on ? EmberColors.gold : EmberColors.line),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              key: const ValueKey('wild-toggle'),
              value: on,
              onChanged: change,
              activeThumbColor: EmberColors.gold,
              title: Text(
                'Wildfire',
                style: EmberText.h2.copyWith(color: EmberColors.gold),
              ),
              subtitle: Text(
                '${skill.name} • ${skill.rule}',
                style: EmberText.body,
              ),
            ),
            if (on)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(
                  'Pick a relic below to start. Your lowest die can gain up to +96. Play another die and leave the glowing one unspent to double your next charge.',
                  style: EmberText.bodyDim,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WildGuide extends StatelessWidget {
  const _WildGuide(this.c);
  final GameController c;
  @override
  Widget build(BuildContext context) {
    final h = c.hunt!, skill = _identity(c);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Wildfire • ${skill.name}',
            style: EmberText.h2.copyWith(color: EmberColors.gold),
          ),
          Text('${skill.rule}. Base limit 12.', style: EmberText.body),
          Text(
            '${catalyst(h.relic)} for ×2. Triple + straight doubles it again.',
            style: EmberText.bodyDim,
          ),
          const Text(
            'Lowest die gets the bonus. Rerolls recalculate it. Spend another die but leave the charge unused to bank ×2, ×4, then ×8. Limit +96. Block with a charge of +8 or more to add 3 burn.',
            style: EmberText.bodyDim,
          ),
          const Text(
            'Furnace • Four alike add 6 before the base cap.\n'
            'Chorus • With a triple, each pair die gets +3 instead of +1.\n'
            'Spire • A straight of five or more adds 4 to the first die showing its highest number.',
            style: EmberText.bodyDim,
          ),
          Text(
            h.spent
                ? 'Spent +${h.bonus}'
                : h.charged > 0
                ? '${h.chain} → +${h.bonus} on die ${h.charged}'
                : 'Bank ×${1 << h.bankLevel}',
            style: EmberText.label.copyWith(color: EmberColors.gold),
          ),
        ],
      ),
    );
  }
}

/// Keep the real die alive throughout a roll. The overlay paints only on
/// the charged index, and never participates in input or layout.
class _WildDie extends StatelessWidget {
  const _WildDie({
    required this.hunt,
    required this.index,
    required this.child,
  });
  final Hunt? hunt;
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final h = hunt;
    if (h == null || !h.wild) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (h.charged == index)
          Positioned.fill(
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                key: ValueKey('${h.bonus}-${h.chain}'),
                tween: Tween(begin: Motion.instance.reduced ? 1 : 0, end: 1),
                duration: Motion.instance.reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 850),
                builder: (context, t, _) => CustomPaint(
                  painter: _Flare(t, h.bonus),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Transform.scale(
                      scale: 1 + .2 * math.sin(math.pi * t),
                      child: Container(
                        decoration: BoxDecoration(
                          color: h.bonus >= 16
                              ? const Color(0xffffa6ed)
                              : EmberColors.gold,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: EmberColors.bg, width: 1.5),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          '+${h.bonus}',
                          semanticsLabel: 'Wildfire plus ${h.bonus}',
                          style: EmberText.label.copyWith(
                            fontSize: 12,
                            color: EmberColors.bg,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Flare extends CustomPainter {
  const _Flare(this.t, this.amount);
  final double t;
  final int amount;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width * .49;
    final c = Offset(size.width * .5, size.height * .4);
    final color = amount >= 16 ? const Color(0xffffa6ed) : EmberColors.gold;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2;
    for (int i = 0; i < 4; i++) {
      final angle = math.pi * (i * .5 + t * .9);
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        angle,
        1.05,
        false,
        pen,
      );
    }
    if (t >= 1) return;
    pen.color = color.withValues(alpha: 1 - t);
    for (int i = 0; i < 14; i++) {
      final v = Offset.fromDirection(i * math.pi / 7 + .2 * t);
      final pos = c + v * r * (.65 + t * (i.isEven ? .7 : 1));
      canvas.drawLine(pos, pos + v * 5, pen);
    }
  }

  @override
  bool shouldRepaint(_Flare old) => old.t != t || old.amount != amount;
}

class _WildPlan extends StatelessWidget {
  const _WildPlan(this.h, this.p);
  final Hunt h;
  final BattlePlan p;
  @override
  Widget build(BuildContext context) {
    final used = h.spent || p.moves.any((m) => m.die == h.charged);
    final canVent =
        h.bonus >= 8 && h.charged > 0 && p.value(h.charged, 'block') != null;
    final canBank = h.charged > 0 && !used && (p.moves.isNotEmpty || h.played);
    final message = h.spent
        ? 'Spent +${h.bonus}'
        : h.charged == 0
        ? 'No charge • Bank ×${1 << h.bankLevel}'
        : '${h.chain} → +${h.bonus} on die ${h.charged}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        '$message${canVent ? " • Block adds 3 burn" : ""}${canBank && (!p.finished || p.kills) ? " • Bank ×${1 << math.min(3, h.bankLevel + 1)} if unused" : ""}',
        style: EmberText.body.copyWith(color: EmberColors.gold),
      ),
    );
  }
}

class _Firebreak extends StatelessWidget {
  const _Firebreak({super.key, required this.block, required this.charge});
  final int charge;
  final bool block;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 930),
      builder: (context, t, _) =>
          ClipRect(child: CustomPaint(painter: _Burst(t, block, charge))),
    ),
  );
}

class _Burst extends CustomPainter {
  const _Burst(this.t, this.block, this.charge);
  final int charge;
  final double t;
  final bool block;
  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final color = block ? const Color(0xff6feaff) : const Color(0xffff70be);
    final origin = Offset(size.width * (block ? .20 : .80), size.height * .60);
    final v = t;
    if (v == 0) return;
    final reach = math.min(size.width * .35, size.height * .8);
    final radius = reach * Curves.easeOutCubic.transform(v);
    final fade = (1 - v) * (1 - v);
    final ink = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..color = color.withValues(alpha: .85 * fade)
      ..strokeWidth = 4 * fade;
    // Match the contact frame. A shield knits inward, an attack splits
    // outward. At the upper tiers a second ring of faceted shards follows.
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    final facets = block ? 6 : 8;
    final step = 2 * math.pi / facets;
    final span = block ? reach * (.40 + .58 * fade) : radius * 1.08;
    final turn = (block ? -1 : 1) * fade * .55 - math.pi / 2;
    final path = Path();
    for (int i = 0; i < facets; i++) {
      final p = Offset.fromDirection(i * step + turn, span);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: .23 * fade));
    canvas.drawPath(path, ink);
    if (charge >= 48) {
      final n = charge >= 96 ? 12 : 6;
      final shimmer = math.sin(math.pi * v);
      for (int i = 0; i < n; i++) {
        final ray = Offset.fromDirection(2 * math.pi * i / n + turn);
        final normal = Offset(-ray.dy, ray.dx);
        final center = ray * (radius * (i.isEven ? .95 : .72));
        final a = ray * (reach * .18 * shimmer);
        final b = normal * (reach * .05 * shimmer);
        final gem = Path()
          ..addPolygon([center + a, center + b, center - a, center - b], true);
        canvas.drawPath(
          gem,
          Paint()
            ..color = (i.isEven ? const Color(0xffffdf77) : Colors.white)
                .withValues(alpha: 1 - v),
        );
      }
    }
    canvas.restore();
    canvas.drawCircle(origin, radius, ink);
    ink
      ..color = const Color(0xffffe6a3).withValues(alpha: fade)
      ..strokeWidth = 2;
    canvas.drawCircle(origin, radius * .78, ink);
    for (int i = 0; i < 30; i++) {
      final axis = Offset.fromDirection(i * 2.4 + v * .24);
      final drift = Offset(0, reach * v * v * .28);
      final tail = origin + axis * radius * (.56 + (i % 5) * .16) + drift;
      ink
        ..color = (i % 3 == 0 ? Colors.white : color).withValues(alpha: 1 - v)
        ..strokeWidth = i.isEven ? 2 : 1;
      canvas.drawLine(tail, tail + axis * (reach * .28 * fade), ink);
    }
  }

  @override
  bool shouldRepaint(_Burst old) =>
      old.t != t || old.block != block || old.charge != charge;
}
