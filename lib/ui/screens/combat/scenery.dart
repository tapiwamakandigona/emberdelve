// lib/ui/screens/combat/scenery.dart — part of screens.dart (see library header there).
// Two loose things in every fighting room: one on a chain, one on the floor.
// Heavy blows rock them, and a tap does too. They change nothing in the fight.
part of '../../screens.dart';

/// What hangs and what stands in each room, by stage painting.
const Map<String, ({String hangs, String stands})> sceneryFor = {
  'kiln': (hangs: 'lantern', stands: 'pot'),
  'ash': (hangs: 'sign', stands: 'pot'),
  'seam': (hangs: 'lantern', stands: 'crystal'),
  'crown': (hangs: 'lantern', stands: 'brazier'),
  'deep': (hangs: 'bell', stands: 'pot'),
  'nadir': (hangs: 'bell', stands: 'crystal'),
};

/// Prop sprites: size in art pixels, sound and glow when touched.
const Map<String, ({int w, int h, String sound, double rate, Color? glow})>
_props = {
  'lantern': (w: 17, h: 27, sound: 'dice_iron', rate: .9, glow: Color(0xFFFF9A3D)),
  'sign': (w: 24, h: 22, sound: 'dice_stone', rate: .8, glow: null),
  'bell': (w: 16, h: 24, sound: 'bell_toll', rate: 1.7, glow: null),
  'pot': (w: 22, h: 21, sound: 'dice_stone', rate: 1.1, glow: null),
  'crystal': (w: 24, h: 29, sound: 'dice_glass', rate: 1.2, glow: Color(0xFFB678FF)),
  'brazier': (w: 28, h: 21, sound: 'steam', rate: 1.2, glow: Color(0xFFFF7A29)),
};

/// A blow the room felt: [n] counts them, [force] is 0 to 1.
typedef RoomShake = ({int n, double force});

class _Scenery extends StatelessWidget {
  const _Scenery({
    required this.room,
    required this.shakes,
    required this.onTouch,
    required this.size,
  });
  final String room;
  final ValueListenable<RoomShake> shakes;

  /// Called with the sound to play. Returns false when the tap belongs to
  /// something else (the fight is resolving and a tap means "faster").
  final bool Function(String sound, double rate) onTouch;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final set = sceneryFor[room];
    // A squeezed stage has no air for a chain or floor for a pot.
    if (set == null || size.height < 150 || size.width < 280) {
      return const SizedBox.shrink();
    }
    final px = size.height >= 260 ? 2.0 : 1.6;
    return ExcludeSemantics(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: size.width * .46 - 34,
            width: 68,
            child: _Prop(
              set.hangs,
              key: ValueKey('hangs-${set.hangs}'),
              px: px,
              chain: size.height * .16,
              shakes: shakes,
              onTouch: onTouch,
            ),
          ),
          Positioned(
            bottom: size.height * .11,
            left: size.width * .5 - 34,
            width: 68,
            child: _Prop(
              set.stands,
              key: ValueKey('stands-${set.stands}'),
              px: px,
              shakes: shakes,
              onTouch: onTouch,
            ),
          ),
        ],
      ),
    );
  }
}

class _Prop extends StatefulWidget {
  const _Prop(
    this.id, {
    super.key,
    required this.px,
    required this.shakes,
    required this.onTouch,
    this.chain,
  });
  final String id;
  final double px;

  /// Length of the chain it hangs from; null when it stands on the floor.
  final double? chain;
  final ValueListenable<RoomShake> shakes;
  final bool Function(String sound, double rate) onTouch;

  @override
  State<_Prop> createState() => _PropState();
}

class _PropState extends State<_Prop> with SingleTickerProviderStateMixin {
  // Runs only after something touched the prop. At rest it costs nothing.
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.chain == null ? 900 : 2600),
  );
  double _force = 0, _from = 0, _side = 1;
  bool _lit = false;

  @override
  void initState() {
    super.initState();
    widget.shakes.addListener(_shaken);
  }

  @override
  void didUpdateWidget(_Prop old) {
    super.didUpdateWidget(old);
    if (old.shakes == widget.shakes) return;
    old.shakes.removeListener(_shaken);
    widget.shakes.addListener(_shaken);
  }

  @override
  void dispose() {
    widget.shakes.removeListener(_shaken);
    _t.dispose();
    super.dispose();
  }

  void _shaken() => _rock(widget.shakes.value.force, lit: false);

  void _rock(double force, {required bool lit}) {
    if (!mounted) return;
    // A second push starts from where the first one left it.
    _from = _angle;
    _side = -_side;
    _force = force;
    _lit = lit;
    if (Motion.instance.reduced && !lit) return;
    _t.forward(from: 0);
  }

  /// The swing now, in radians: a damped pendulum.
  double get _angle {
    if (!_t.isAnimating || Motion.instance.reduced) return 0;
    final t = _t.value, fade = math.exp(-3.4 * t) * (1 - t);
    final turn = t * 2 * math.pi * (widget.chain == null ? 3 : 2.5);
    final most = widget.chain == null ? .13 : .34;
    return fade * (_from * math.cos(turn) + _side * _force * most * math.sin(turn));
  }

  @override
  Widget build(BuildContext context) {
    final prop = _props[widget.id]!;
    final chain = widget.chain;
    final sprite = Image.asset(
      'assets/images/props/${widget.id}.png',
      width: prop.w * widget.px,
      height: prop.h * widget.px,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.none,
      gaplessPlayback: true,
      // Behind the fighters: a step darker than they are.
      color: const Color(0xFFC9BFCB),
      colorBlendMode: BlendMode.modulate,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (widget.onTouch(prop.sound, prop.rate)) _rock(1, lit: true);
      },
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _t,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (chain != null)
                CustomPaint(size: Size(6, chain), painter: const _ChainPainter()),
              sprite,
            ],
          ),
          builder: (_, child) {
            final angle = _angle;
            final glow = prop.glow;
            final flare = _lit && _t.isAnimating && glow != null
                ? math.exp(-4 * _t.value) * (1 - _t.value)
                : 0.0;
            // A thing on the floor also jumps a little.
            final hop = chain != null || angle == 0
                ? 0.0
                : math.sin((_t.value * 5).clamp(0, 1) * math.pi) * 5 * _force;
            return Transform(
              alignment: chain != null
                  ? Alignment.topCenter
                  : Alignment.bottomCenter,
              transform: Matrix4.translationValues(0, -hop, 0)..rotateZ(angle),
              child: flare < .02
                  ? child
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(0, chain == null ? 0 : .5),
                          radius: .8,
                          colors: [
                            glow!.withValues(alpha: .6 * flare),
                            glow.withValues(alpha: 0),
                          ],
                        ),
                      ),
                      child: child,
                    ),
            );
          },
        ),
      ),
    );
  }
}

/// Square links, light then dark, on the props' own pixel grid.
class _ChainPainter extends CustomPainter {
  const _ChainPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final light = Paint()..color = const Color(0xFF4A3B36);
    final dark = Paint()..color = const Color(0xFF1D1517);
    for (var y = 0.0, i = 0; y < size.height; y += 4, i++) {
      final h = math.min(4.0, size.height - y);
      canvas.drawRect(Rect.fromLTWH(0, y, 6, h), dark);
      canvas.drawRect(Rect.fromLTWH(i.isEven ? 1 : 2, y, i.isEven ? 4 : 2, h), light);
    }
  }

  @override
  bool shouldRepaint(_ChainPainter old) => false;
}
