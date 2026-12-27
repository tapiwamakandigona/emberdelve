// lib/ui/widgets.dart — shared UI atoms built to the design system.
// De-Flutter pass: buttons are painted (chamfered slabs, 3 tiers), dice render
// as real die faces (pips over the die art), HP bars are segmented ember bars
// with a damage ghost trail, and panels light warm-from-below.
import 'dart:math' as math;
import 'dart:ui' as ui show Image, PictureRecorder;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../audio/audio_service.dart';
import '../l10n/strings.dart';
import '../data/dice.dart';
import '../data/skins.dart';
import '../data/finishes.dart';
import '../sim/run_dice.dart';
import 'art.dart';
import 'die_material.dart';
import 'flash_toast.dart';
import 'theme.dart';

// ---------------------------------------------------------------------------
// Tablet-portrait clamp (v0.26.0). Menu-family and in-run column screens cap
// their content at [kMaxContentWidth] and center it, so an 800dp-wide tablet
// doesn't stretch buttons and cards edge to edge. Full-bleed layers
// (Vignette, EmberDrift, parallax, the in-run _TopBar HUD) stay OUTSIDE the
// clamp. Combat and the map are untouched — they scale by design.
// ---------------------------------------------------------------------------
const double kMaxContentWidth = 560;

class ContentClamp extends StatelessWidget {
  final Widget child;
  const ContentClamp({required this.child, super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: kMaxContentWidth),
      child: child,
    ),
  );
}

// ---------------------------------------------------------------------------
// Buttons — three painted tiers: primary ember / secondary charcoal / ghost.
// ---------------------------------------------------------------------------
/// The Kept Line's fit answers, keyed by label, padding, text scale and
/// room (see [_EmberButtonState.build]). Bounded; cleared past 256 entries.
final Map<String, bool> _glyphFitCache = {};

class EmberButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final bool danger;
  final bool ghost;
  final IconData? icon;

  /// Compact vertical padding for short screens (combat action zone).
  final bool dense;

  /// Three verbs in one row: slim sides and a label that scales, never wraps.
  final bool tight;

  /// v0.122.0 The Spoken Delve: what a screen reader says, when the drawn
  /// label alone would be cryptic (the shop's bare-number price button).
  /// Null = speak [label], as ever.
  final String? semanticLabel;
  const EmberButton(
    this.label, {
    super.key,
    this.onTap,
    this.primary = false,
    this.danger = false,
    this.ghost = false,
    this.icon,
    this.dense = false,
    this.tight = false,
    this.semanticLabel,
  });

  @override
  State<EmberButton> createState() => _EmberButtonState();
}

class _EmberButtonState extends State<EmberButton> {
  bool _down = false;
  static TextStyle _labelStyle(Color fg) => TextStyle(
    fontFamily: 'Cinzel',
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: fg,
    letterSpacing: 0.6,
  );

  @override
  Widget build(BuildContext context) {
    final label = tr(context, widget.label);
    final screenW = MediaQuery.sizeOf(context).width;
    final narrow = screenW < 340;
    final hPad = narrow ? Space.l : Space.xl;
    final enabled = widget.onTap != null;
    final tier = widget.danger
        ? _ButtonTier.danger
        : widget.primary
        ? _ButtonTier.primary
        : widget.ghost
        ? _ButtonTier.ghost
        : _ButtonTier.secondary;
    final fg = !enabled
        ? EmberColors.textDisabled
        : switch (tier) {
            _ButtonTier.primary ||
            _ButtonTier.danger => const Color(0xFF17110A),
            _ButtonTier.secondary => EmberColors.textPrimary,
            _ButtonTier.ghost => EmberColors.textDim,
          };
    // The Kept Line (see below): would the label fit on one line beside its
    // glyph if this button ran the full width of the screen (Space.l
    // margins, as every full-width button is laid out)? MediaQuery rather
    // than LayoutBuilder — buttons sit inside IntrinsicHeight rows.
    var glyphFits = true;
    if (widget.icon != null) {
      final room = screenW - 2 * Space.l - 2 * hPad - 18 - Space.s;
      final scaler = MediaQuery.textScalerOf(context);
      // PERF: the answer depends only on label, size, scale and room — never
      // on color or press state — so it is laid out once per distinct
      // question, not on every rebuild (a pressed button rebuilds twice;
      // the combat bar's buttons rebuild with every hand refresh).
      final key = '$label|$hPad|${scaler.scale(10)}|$room';
      glyphFits = _glyphFitCache.putIfAbsent(key, () {
        if (_glyphFitCache.length > 256) _glyphFitCache.clear();
        final painter = TextPainter(
          text: TextSpan(text: label, style: _labelStyle(fg)),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout();
        final fits = painter.width <= room;
        painter.dispose();
        return fits;
      });
    }
    void handleTap() {
      AudioService.instance?.playSfx('ui_tap', volume: 0.8);
      widget.onTap!();
    }

    // One merged semantics node per button: TalkBack reads the label and can
    // activate it; the drawn (CustomPaint) chrome is invisible to a11y.
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel == null
          ? label
          : tr(context, widget.semanticLabel!),
      onTap: enabled ? handleTap : null,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTap: enabled ? handleTap : null,
        // PERF: the press animation (AnimatedScale over a painted slab, plus
        // the primary tier's MaskFilter.blur under-glow) used to repaint the
        // whole screen for its full 80ms — so hammering a button held the
        // entire UI in a repaint storm. The boundary keeps it to this button.
        child: RepaintBoundary(
          child: AnimatedScale(
            scale: _down ? 0.95 : 1.0,
            duration: Duration(milliseconds: _down ? 65 : 140),
            curve: _down ? Curves.easeOut : Curves.easeOutBack,
            child: CustomPaint(
              painter: _ButtonPainter(
                tier: tier,
                enabled: enabled,
                down: _down,
              ),
              child: Padding(
                // v0.180.0 The Whole Word: on 320 px phones the ATTACK /
                // BLOCK pair shares one row, and xl side padding left 90 px
                // for icon + label — Cinzel broke "ATTACK" mid-word. Buttons
                // on narrow screens keep l padding; nothing else moves.
                // (MediaQuery, not LayoutBuilder: buttons sit inside
                // IntrinsicHeight rows that ask for intrinsic sizes.)
                padding: EdgeInsets.symmetric(
                  horizontal: widget.tight
                      ? Space.s
                      : narrow
                      ? Space.l
                      : Space.xl,
                  vertical: widget.dense ? Space.m : Space.l,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // v0.180.0 The Kept Line: a long label with a leading
                    // glyph wrapped to two lines on small phones ('Rest —
                    // heal 13 HP (10 to 23)' at 320; 'Kindle the Forge —
                    // 4,99 US$' at 360 under Play's longer price formats).
                    // The glyph is decoration; the words are the button.
                    // When the label would not fit beside the glyph on a
                    // full-width button, the glyph steps aside and the
                    // words keep their one line. Short labels keep theirs.
                    if (widget.icon != null && glyphFits && !widget.tight) ...[
                      Icon(widget.icon, size: 18, color: fg),
                      const SizedBox(width: Space.s),
                    ],
                    // Flexible + soft-wrap (v0.3.1 F4): long labels (event
                    // options) wrap to a second line instead of clipping
                    // off-screen at phone widths.
                    Flexible(
                      child: widget.tight
                          ? FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                style: _labelStyle(fg),
                              ),
                            )
                          : Text(
                              label,
                              textAlign: TextAlign.center,
                              softWrap: true,
                              style: _labelStyle(fg),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _ButtonTier { primary, secondary, ghost, danger }

/// Chamfered slab with a warm-from-below gradient, dark rim, top char line
/// and (primary) an ember under-glow — a drawn button, not a Material one.
class _ButtonPainter extends CustomPainter {
  final _ButtonTier tier;
  final bool enabled;
  final bool down;
  _ButtonPainter({
    required this.tier,
    required this.enabled,
    required this.down,
  });

  Path _slab(Size s, [double inset = 0]) {
    const c = 9.0; // chamfer
    final r = Rect.fromLTWH(
      inset,
      inset,
      s.width - 2 * inset,
      s.height - 2 * inset,
    );
    return Path()
      ..moveTo(r.left + c, r.top)
      ..lineTo(r.right - c, r.top)
      ..lineTo(r.right, r.top + c)
      ..lineTo(r.right, r.bottom - c)
      ..lineTo(r.right - c, r.bottom)
      ..lineTo(r.left + c, r.bottom)
      ..lineTo(r.left, r.bottom - c)
      ..lineTo(r.left, r.top + c)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final slab = _slab(size);
    final rect = Offset.zero & size;
    final dim = down ? 0.12 : 0.0;

    if (!enabled) {
      canvas.drawPath(slab, Paint()..color = EmberColors.surface);
      canvas.drawPath(
        slab,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = EmberColors.line.withValues(alpha: 0.6),
      );
      return;
    }

    List<Color> grad;
    Color rim;
    switch (tier) {
      case _ButtonTier.primary:
        grad = const [Color(0xFFC2661B), Color(0xFFF08A2C), Color(0xFFFFB65C)];
        rim = const Color(0xFF4A2508);
        // Under-glow (warm light spilling below).
        canvas.drawPath(
          _slab(size).shift(const Offset(0, 3)),
          Paint()
            ..color = EmberColors.ember.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
        break;
      case _ButtonTier.danger:
        grad = const [Color(0xFF7E2424), Color(0xFFC24040), Color(0xFFE07B5B)];
        rim = const Color(0xFF3D0F0F);
        break;
      case _ButtonTier.secondary:
        grad = const [Color(0xFF221A2E), Color(0xFF2A2136), Color(0xFF3B2F4C)];
        rim = EmberColors.line;
        break;
      case _ButtonTier.ghost:
        canvas.drawPath(
          slab,
          Paint()..color = Colors.black.withValues(alpha: 0.25),
        );
        canvas.drawPath(
          slab,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = EmberColors.textDim.withValues(alpha: 0.5),
        );
        return;
    }

    canvas.drawPath(
      slab,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [for (final c in grad) Color.lerp(c, Colors.black, dim)!],
        ).createShader(rect),
    );
    // Char line along the top (cool shadow side).
    canvas.drawLine(
      const Offset(10, 1.2),
      Offset(size.width - 10, 1.2),
      Paint()
        ..strokeWidth = 2
        ..color = Colors.black.withValues(alpha: 0.28),
    );
    // Hot edge along the bottom (lit side).
    if (tier == _ButtonTier.primary || tier == _ButtonTier.danger) {
      canvas.drawLine(
        Offset(10, size.height - 1.6),
        Offset(size.width - 10, size.height - 1.6),
        Paint()
          ..strokeWidth = 2.4
          ..color = const Color(0xFFFFE0A3).withValues(alpha: 0.55),
      );
    } else {
      canvas.drawLine(
        Offset(10, size.height - 1.4),
        Offset(size.width - 10, size.height - 1.4),
        Paint()
          ..strokeWidth = 1.6
          ..color = EmberColors.ember.withValues(alpha: 0.25),
      );
    }
    // Forged diagonal specular sheen on primary/danger slabs.
    if (tier == _ButtonTier.primary || tier == _ButtonTier.danger) {
      canvas.save();
      canvas.clipPath(slab);
      final sheen = Path()
        ..moveTo(size.width * 0.08, 0)
        ..lineTo(size.width * 0.28, 0)
        ..lineTo(size.width * 0.14, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        sheen,
        Paint()..color = Colors.white.withValues(alpha: down ? 0.05 : 0.13),
      );
      canvas.restore();
    }
    // Forged corner rivets at the chamfer anchors.
    final rivetColor = tier == _ButtonTier.primary || tier == _ButtonTier.danger
        ? const Color(0xFFFFE0A3).withValues(alpha: 0.45)
        : EmberColors.textDim.withValues(alpha: 0.28);
    final rivet = Paint()..color = rivetColor;
    for (final pt in [
      const Offset(10.5, 6.0),
      Offset(size.width - 10.5, 6.0),
      Offset(10.5, size.height - 6.0),
      Offset(size.width - 10.5, size.height - 6.0),
    ]) {
      canvas.drawCircle(pt, 1.25, rivet);
    }
    canvas.drawPath(
      slab,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = rim,
    );
  }

  @override
  bool shouldRepaint(covariant _ButtonPainter old) =>
      old.tier != tier || old.enabled != enabled || old.down != down;
}

// ---------------------------------------------------------------------------
/// A labelled resource pip (embers / gold), value bright, label micro.
class ResourcePip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final int value;
  final String label;
  final String? imageAsset; // painted currency icon; falls back to [icon]
  const ResourcePip(
    this.icon,
    this.color,
    this.value,
    this.label, {
    super.key,
    this.imageAsset,
  });
  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$value ${label.toLowerCase()}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (imageAsset != null)
            Image.asset(
              imageAsset!,
              width: 18,
              height: 18,
              filterQuality: FilterQuality.medium,
            )
          else
            Icon(icon, size: 18, color: color),
          const SizedBox(width: Space.xs),
          Text(
            '$value',
            style: EmberText.value.copyWith(fontSize: 18, color: color),
          ),
          const SizedBox(width: Space.xs),
          Text(tr(context, label), style: EmberText.micro),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// StatBar — segmented ember bar with a chip-away ghost trail on damage.
// ---------------------------------------------------------------------------
class StatBar extends StatefulWidget {
  final int value;
  final int max;
  final int block;
  final Color color;
  final String label;
  const StatBar({
    super.key,
    required this.value,
    required this.max,
    required this.color,
    required this.label,
    this.block = 0,
  });

  @override
  State<StatBar> createState() => _StatBarState();
}

class _StatBarState extends State<StatBar> {
  late double _ghost = _frac; // lags behind on damage (chip-away trail)

  double get _frac =>
      widget.max <= 0 ? 0.0 : (widget.value / widget.max).clamp(0.0, 1.0);

  @override
  void didUpdateWidget(StatBar old) {
    super.didUpdateWidget(old);
    if (old.value > widget.value) {
      // keep ghost at the old level; TweenAnimationBuilder eases it down.
      _ghost = old.max <= 0 ? 0.0 : (old.value / old.max).clamp(0.0, 1.0);
    } else {
      _ghost = _frac;
    }
  }

  @override
  Widget build(BuildContext context) {
    final frac = _frac;
    return Semantics(
      label:
          '${widget.label.toLowerCase()}: ${widget.value} of ${widget.max} HP'
          '${widget.block > 0 ? ', ${widget.block} block' : ''}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${widget.value}',
                style: EmberText.value.copyWith(fontSize: 20),
              ),
              Text(
                ' / ${widget.max}',
                style: EmberText.bodyDim.copyWith(fontSize: 14),
              ),
              const Spacer(),
              if (widget.block > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.s,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: EmberColors.block.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: EmberColors.block.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.shield,
                        size: 13,
                        color: EmberColors.block,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${widget.block}',
                        style: EmberText.value.copyWith(
                          fontSize: 15,
                          color: EmberColors.block,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: Space.xs),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: _ghost, end: frac),
            // Experimental loop C0-03: at 0 HP the chip-away trail drains
            // fast — a grey stub lingering on a dead foe's bar read as HP
            // still left. Every other hit keeps the slower trail.
            duration: Duration(milliseconds: frac <= 0 ? 420 : 700),
            curve: frac <= 0
                ? const Interval(0.2, 1.0, curve: Curves.easeOut)
                : const Interval(0.45, 1.0, curve: Curves.easeOut),
            builder: (context, ghost, _) => TweenAnimationBuilder<double>(
              tween: Tween(end: frac),
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              builder: (context, fill, _) => CustomPaint(
                painter: _SegBarPainter(
                  fill: fill,
                  ghost: ghost,
                  max: widget.max,
                  color: widget.color,
                ),
                size: const Size(double.infinity, 12),
              ),
            ),
          ),
          const SizedBox(height: Space.xs),
          // Captions are one line by design; scale down rather than wrap so
          // a long tell (v0.87.0 'NEARLY SPENT') can never nudge the combat
          // column into overflow at narrow widths or large text scales.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(widget.label, style: EmberText.micro, maxLines: 1),
          ),
        ],
      ),
    );
  }
}

/// Skinned bar: charcoal trough, warm-from-below fill gradient, segment
/// notches every 10 points, and a pale ghost strip where HP just was.
class _SegBarPainter extends CustomPainter {
  final double fill;
  final double ghost;
  final int max;
  final Color color;
  _SegBarPainter({
    required this.fill,
    required this.ghost,
    required this.max,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(3),
    );
    canvas.drawRRect(r, Paint()..color = const Color(0xFF171021));
    // Ghost trail (recently lost chunk).
    if (ghost > fill) {
      canvas.drawRect(
        Rect.fromLTWH(
          size.width * fill,
          1,
          size.width * (ghost - fill),
          size.height - 2,
        ),
        Paint()..color = const Color(0xFFEDE6DA).withValues(alpha: 0.45),
      );
    }
    // Fill, lit from below with a crisp specular ridge and hot leading edge.
    if (fill > 0) {
      final fw = size.width * fill;
      canvas.drawRect(
        Rect.fromLTWH(0, 1, fw, size.height - 2),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(color, Colors.black, 0.32)!,
              color,
              Color.lerp(color, const Color(0xFFFFE0A3), 0.50)!,
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );
      // Top glossy specular highlight.
      canvas.drawRect(
        Rect.fromLTWH(1, 1.5, math.max(0.0, fw - 2), 2.0),
        Paint()..color = Colors.white.withValues(alpha: 0.22),
      );
      // Hot glowing leading edge when partially filled.
      if (fill < 0.995 && fw > 3) {
        canvas.drawLine(
          Offset(fw - 0.8, 1.5),
          Offset(fw - 0.8, size.height - 1.5),
          Paint()
            ..strokeWidth = 2.0
            ..color = const Color(0xFFFFF3D6).withValues(alpha: 0.78),
        );
      }
    }
    // Segment notches every 10 points.
    if (max > 10) {
      final seg = Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..strokeWidth = 1.4;
      for (var v = 10; v < max; v += 10) {
        final x = size.width * v / max;
        canvas.drawLine(Offset(x, 1), Offset(x, size.height - 1), seg);
      }
    }
    // Rim.
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF3A3148),
    );
  }

  @override
  bool shouldRepaint(covariant _SegBarPainter old) =>
      old.fill != fill ||
      old.ghost != ghost ||
      old.max != max ||
      old.color != color;
}

// ---------------------------------------------------------------------------
// DieChip — a real die: the die art with pips painted per rolled value, and a
// physical tumble (rotation + bounce) when a new roll lands.
// ---------------------------------------------------------------------------
class DieChip extends StatefulWidget {
  final String dieId;
  final int? value;
  final bool assigned;
  final bool selected;
  final bool maxed;
  final VoidCallback? onTap;

  /// Increment per roll to trigger the tumble; [tumbleDelayMs] staggers dice.
  final int rollToken;
  final int tumbleDelayMs;

  /// LFP-2c: what this die actually contributed when it was assigned
  /// (modifiers, combos and relics included) — shown on the spent label so
  /// "5 rolled, 7 landed" stops being silent arithmetic.
  final int? contribution;

  /// LFP-1: physical throw-in. When true, a roll flings the die from the
  /// thumb's throw origin (bottom-center of the screen) in an arc with spin
  /// and one soft bounce before it settles into its tray slot — instead of
  /// the in-place hop. Pure presentation: the result is sim-determined
  /// before the animation starts, and total flight stays inside the same
  /// 520ms budget so pacing doesn't slow.
  final bool flight;

  /// LFP-1b: fires once when a flying die lands (the stagger across the
  /// tray turns per-die light haptics into a rattle).
  final VoidCallback? onSettle;

  /// v0.4.3 P1: cosmetic dice skin id (data/skins.dart). Null or unknown
  /// falls back to the default bone skin, which renders exactly as before
  /// skins existed. Paint only — never touches values, faces, or semantics.
  final String? skin;

  /// v7: the run ledger, needed to resolve a run-local `custom_N` id to its
  /// catalog base plus tempered face/rune. Null everywhere a catalog id is
  /// shown outside a run (menus, skin previews, shop stock).
  final Map? run;
  const DieChip(
    this.dieId, {
    super.key,
    this.value,
    this.assigned = false,
    this.selected = false,
    this.maxed = false,
    this.onTap,
    this.rollToken = 0,
    this.tumbleDelayMs = 0,
    this.contribution,
    this.flight = false,
    this.onSettle,
    this.skin,
    this.run,
  });

  @override
  State<DieChip> createState() => _DieChipState();
}

@visibleForTesting
Matrix4 debugDiePerspectiveTransform({
  required int sides,
  required int value,
  required bool selected,
  required bool maxed,
  required bool spent,
  required bool flight,
  required double flightProgress,
}) {
  final pose = _resolvedDiePose(
    sides: sides,
    value: value,
    selected: selected,
    maxed: maxed,
    spent: spent,
    flight: flight,
    flightProgress: flightProgress,
  );
  return _diePerspectiveMatrix(pose);
}

@visibleForTesting
CustomPainter debugDimensionalDiePainter({
  required int sides,
  required int value,
  required bool selected,
  required bool maxed,
}) => _FacePainter(
  value: value,
  sides: sides,
  selected: selected,
  maxed: maxed,
  dimensional: true,
  ringColor: selected
      ? EmberColors.ember
      : maxed
      ? EmberColors.gold
      : null,
);

Matrix4 _diePerspectiveMatrix(
  ({double pitch, double yaw, double lift, double squash}) pose,
) => Matrix4.identity()
  ..setEntry(3, 2, 0.0018)
  ..rotateX(pose.pitch)
  ..rotateY(pose.yaw)
  ..scaleByDouble(1.0 + pose.squash, 1.0 - pose.squash, 1.0, 1.0);

({double pitch, double yaw, double lift, double squash}) _resolvedDiePose({
  required int sides,
  required int value,
  required bool selected,
  required bool maxed,
  required bool spent,
  required bool flight,
  required double flightProgress,
}) {
  // The non-flight rest pose intentionally stays level: dimensionality comes
  // from its thickness, directional light and contact shadow. Flight uses a
  // stable per-face/per-state direction so the same resolved die always has
  // the same presentation pose.
  if (!flight || flightProgress >= 1) {
    return (pitch: 0, yaw: 0, lift: 0, squash: 0);
  }
  final dir = (sides + value + (selected ? 1 : 0) + (maxed ? 1 : 0)).isEven
      ? 1.0
      : -1.0;
  const split = _DieChipState._flightSplit;
  if (flightProgress < split) {
    final ft = Curves.easeOutCubic.transform(flightProgress / split);
    final travel = 1.0 - ft;
    return (
      pitch: -0.24 * travel + 0.06 * math.sin(ft * math.pi),
      yaw: dir * 0.30 * travel,
      lift: math.sin(ft * math.pi) * 30,
      squash: 0,
    );
  }
  final st = ((flightProgress - split) / (1 - split)).clamp(0.0, 1.0);
  final spentWeight = spent ? 0.85 : 1.0;
  return (
    pitch: math.sin(st * math.pi * 2) * 0.065 * (1 - st) * spentWeight,
    yaw: dir * math.sin(st * math.pi * 3) * 0.045 * (1 - st) * spentWeight,
    lift: math.sin(st * math.pi) * 7 * (1 - st * 0.4),
    squash: math.sin(st * math.pi) * 0.055 * (1 - st),
  );
}

class _DieChipState extends State<DieChip> with SingleTickerProviderStateMixin {
  late final AnimationController _tumble = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  // LFP-1: where this throw came from (tray-slot-local delta to the throw
  // origin), captured when the flight starts; null = in-place tumble.
  Offset? _throwDelta;
  bool _settled = true;
  static const double _flightSplit = 0.72; // flight → settle handoff

  @override
  void initState() {
    super.initState();
    _loadArt();
    _tumble.addListener(() {
      // LFP-1b: settle beat — one light haptic per die as it lands.
      if (!_settled && _tumble.value >= _flightSplit) {
        _settled = true;
        widget.onSettle?.call();
      }
    });
  }

  @override
  void didUpdateWidget(DieChip old) {
    super.didUpdateWidget(old);
    if (widget.dieId != old.dieId) _loadArt();
    if (widget.rollToken != old.rollToken && widget.value != null) {
      Future.delayed(Duration(milliseconds: widget.tumbleDelayMs), () {
        if (!mounted) return;
        if (widget.flight) {
          // Capture the chip's slot position NOW (post-layout) and aim the
          // throw from the bottom-center of the screen — where the thumb is.
          final box = context.findRenderObject() as RenderBox?;
          if (box != null && box.attached && box.hasSize) {
            final center = box.localToGlobal(box.size.center(Offset.zero));
            final screen = MediaQuery.sizeOf(context);
            final origin = Offset(screen.width / 2, screen.height - 56);
            _throwDelta = origin - center;
          } else {
            _throwDelta = const Offset(0, 220); // sane fallback: from below
          }
          _settled = false;
        } else {
          _throwDelta = null;
        }
        _tumble.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    _tumble.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final runDie = resolveRunDie(widget.run, widget.dieId);
    final def = runDie.def;
    // Spoken description for TalkBack: die size, face, and state. The painted
    // pips/rings below carry no semantics of their own. A tempered die speaks
    // its rune and face, since the mark painted below is decoration only.
    final a11y = StringBuffer('${def.name}, d${def.size} die');
    if (runDie.custom) {
      a11y.write(
        ', tempered ${runeTierName(runDie.rune, runDie.tier)} '
        'on ${runDie.temperedFace}',
      );
    }
    if (widget.value != null) a11y.write(', rolled ${widget.value}');
    if (widget.maxed && !widget.assigned) a11y.write(', max roll');
    if (widget.assigned) {
      a11y.write(
        widget.contribution != null
            ? ', spent for ${widget.contribution}'
            : ', spent',
      );
    } else if (widget.selected) {
      a11y.write(', selected');
    }
    // v0.3.1 F1: taps are no longer swallowed here for assigned dice — the
    // caller decides (CombatScreen flashes "ALREADY ASSIGNED" feedback).
    return Semantics(
      button: widget.onTap != null,
      label: a11y.toString(),
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _tumble,
          builder: (context, _) {
            final f = _tumble.isAnimating ? _tumble.value : 1.0;
            // While mid-tumble, show cycling faces instead of the result.
            final showValue = widget.value == null
                ? null
                : (f < 0.55 && _tumble.isAnimating)
                ? 1 + ((f * 31).floor() * 7 + widget.tumbleDelayMs) % def.size
                : widget.value;
            final pose = _resolvedDiePose(
              sides: def.size,
              value: showValue ?? widget.value ?? 1,
              selected: widget.selected,
              maxed: widget.maxed,
              spent: widget.assigned,
              flight: widget.flight && _tumble.isAnimating,
              flightProgress: f,
            );
            // In the air a die is one picture, tilted. On the table it is
            // the drawn face again.
            final face =
                (_tumble.isAnimating
                    ? _thrown(context, def, showValue, runDie)
                    : null) ??
                _face(def, showValue, runDie);
            // LFP-1: physical throw — arc in from the throw origin with
            // spin, then one soft bounce as it settles into the slot. The
            // in-place hop remains for non-tray contexts (flight == false).
            if (widget.flight && _throwDelta != null && _tumble.isAnimating) {
              final delta = _throwDelta!;
              Offset offset;
              double rot;
              if (f < _flightSplit) {
                final ft = Curves.easeOutCubic.transform(f / _flightSplit);
                // Straight-line approach + parabolic lift = a thrown arc.
                final lin = Offset.lerp(delta, Offset.zero, ft)!;
                final lift = -math.sin(ft * math.pi) * 30.0;
                // Deterministic per-slot spin, alternating direction so the
                // tray doesn't rotate in lockstep.
                final dir = (widget.tumbleDelayMs ~/ 50).isEven ? 1.0 : -1.0;
                rot =
                    dir *
                    (1.0 - ft) *
                    (0.9 + (widget.tumbleDelayMs % 150) / 300) *
                    2 *
                    math.pi;
                offset = lin + Offset(0, lift);
              } else {
                final st = (f - _flightSplit) / (1 - _flightSplit);
                // One soft bounce with a decaying wobble.
                offset = Offset(
                  0,
                  -math.sin(st * math.pi) * 7.0 * (1 - st * 0.4),
                );
                rot = math.sin(st * math.pi * 3) * 0.06 * (1 - st);
              }
              return Transform.translate(
                offset: offset,
                child: Transform(
                  alignment: Alignment.center,
                  transform: _diePerspectiveMatrix(pose)..rotateZ(rot),
                  child: face,
                ),
              );
            }
            // Rotation settles with a decaying wobble; die hops once.
            final settle = 1.0 - Curves.easeOut.transform(f);
            final rot = math.sin(f * math.pi * 4) * 0.55 * settle;
            final hop = -math.sin(f * math.pi).abs() * 14 * (1.0 - f * 0.6);
            return Transform.translate(
              offset: Offset(0, _tumble.isAnimating ? hop : 0),
              child: Transform(
                alignment: Alignment.center,
                transform: _diePerspectiveMatrix(pose)
                  ..rotateZ(_tumble.isAnimating ? rot : 0),
                child: face,
              ),
            );
          },
        ),
      ),
    );
  }

  // -- The die in the air ---------------------------------------------------
  // A drawn face is some twenty paints with clips and gradients. Tilting all
  // of them made the graphics chip build a program for each on the first Roll
  // of a session, which froze the throw. So the face is drawn once, flat, and
  // the throw moves that picture. Pictures are shared by all dice and kept.
  static final Map<int, ui.Image> _art = {};
  static final Map<Object, ui.Image> _faces = {};
  static const _faceLimit = 64;

  void _loadArt() {
    final size = resolveRunDie(widget.run, widget.dieId).def.size;
    if (_art.containsKey(size)) return;
    final stream = AssetImage(Art.dieIcon(size)).resolve(ImageConfiguration.empty);
    late final ImageStreamListener once;
    once = ImageStreamListener((info, _) {
      _art.putIfAbsent(size, () => info.image.clone());
      info.dispose();
      stream.removeListener(once);
    }, onError: (_, _) => stream.removeListener(once));
    stream.addListener(once);
  }

  /// Null until the die's art is decoded, and then the drawn face is used.
  Widget? _thrown(BuildContext context, DieDef def, int? value, RunDie runDie) {
    final art = _art[def.size];
    if (art == null || value == null || widget.assigned) return null;
    final worn = finishes[widget.skin] ?? dieSkinDef(widget.skin);
    final material = worn.id == defaultDieSkin ? materialFor(def) : null;
    final skin = material ?? worn;
    final maxed = widget.maxed && value == widget.value;
    final ring = maxed
        ? EmberColors.gold
        : def.mods.isNotEmpty
        ? (material == null ? EmberColors.kindElite : Color(material.bodyArgb))
              .withValues(alpha: 0.5)
        : null;
    final scale = MediaQuery.devicePixelRatioOf(context);
    final key = (def.size, value, skin.bodyArgb, skin.inkArgb, ring?.toARGB32(), maxed, scale);
    var image = _faces.remove(key);
    if (image == null) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(scale);
      canvas.drawImageRect(
        art,
        Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
        const Rect.fromLTWH(0, 0, 64, 64),
        Paint()
          ..filterQuality = FilterQuality.none
          ..colorFilter = skin.bodyArgb == 0xFFFFFFFF
              ? null
              : ColorFilter.mode(Color(skin.bodyArgb), BlendMode.modulate),
      );
      _FacePainter(
        inTray: widget.flight,
        value: value,
        sides: def.size,
        maxed: maxed,
        ink: Color(skin.inkArgb),
        dimensional: true,
        ringColor: ring,
      ).paint(canvas, const Size(64, 64));
      final picture = recorder.endRecording();
      final side = (64 * scale).ceil();
      image = picture.toImageSync(side, side);
      picture.dispose();
    }
    _faces[key] = image;
    if (_faces.length > _faceLimit) _faces.remove(_faces.keys.first)!.dispose();
    return SizedBox(
      width: 64,
      height: 80,
      child: Stack(
        children: [
          Positioned(
            top: 1,
            child: CustomPaint(
              size: const Size(64, 64),
              painter: _ThrownPainter(image),
            ),
          ),
          if (runDie.custom)
            Positioned(
              top: 3,
              right: 2,
              child: _RuneMark(
                rune: runDie.rune!,
                face: runDie.temperedFace!,
                tier: runDie.tier,
                live: value == runDie.temperedFace,
              ),
            ),
        ],
      ),
    );
  }

  Widget _face(DieDef def, int? value, RunDie runDie) {
    // v0.3.1 F1: a spent (assigned) die must read as spent — never keep the
    // gold MAX halo or the selection ring on a die whose taps do nothing.
    final glowSelected = widget.selected && !widget.assigned;
    final glowMaxed = widget.maxed && !widget.assigned;
    // v0.4.3 P1: cosmetic skin — a multiply tint over the cream die art plus
    // a matching pip ink. The default bone skin is the identity tint, so an
    // unskinned chip is pixel-identical to pre-skin builds.
    final worn = finishes[widget.skin] ?? dieSkinDef(widget.skin);
    // Bare bone shows what a die is made of. A skin the player chose always
    // wins: it is theirs.
    final material = worn.id == defaultDieSkin ? materialFor(def) : null;
    final skin = material ?? worn;
    final Widget dieArt = skin.bodyArgb == 0xFFFFFFFF
        ? Image.asset(
            'assets/images/ui/dice/die_d${def.size}.png',
            filterQuality: FilterQuality.none,
          )
        : ColorFiltered(
            colorFilter: ColorFilter.mode(
              Color(skin.bodyArgb),
              BlendMode.modulate,
            ),
            child: Image.asset(
              'assets/images/ui/dice/die_d${def.size}.png',
              filterQuality: FilterQuality.none,
            ),
          );
    final borderColor = glowSelected
        ? EmberColors.ember
        : glowMaxed
        ? EmberColors.gold
        : Colors.transparent;
    final ringColor = glowSelected
        ? EmberColors.ember
        : glowMaxed
        ? EmberColors.gold
        : def.mods.isNotEmpty && !widget.assigned
        ? (material == null
                  ? EmberColors.kindElite
                  : Color(material.bodyArgb))
              .withValues(alpha: 0.5)
        : null;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 120),
      opacity: widget.assigned ? 0.35 : 1.0,
      child: Container(
        width: 64,
        height: 80,
        decoration: glowSelected || glowMaxed
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: borderColor.withValues(alpha: 0.55),
                    blurRadius: 12,
                  ),
                ],
              )
            : null,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 64,
              height: 64,
              // Light, pips and ring share one painter. Keeping one
              // RenderCustomPaint per die preserves the pre-upgrade render
              // tree and its rapid-interaction cost.
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      foregroundPainter: _FacePainter(
                        inTray: widget.flight,
                        value: value,
                        sides: def.size,
                        maxed: glowMaxed,
                        selected: glowSelected,
                        ink: Color(skin.inkArgb),
                        dimensional: true,
                        ringColor: ringColor,
                      ),
                      child: dieArt,
                    ),
                  ),
                  // v7: a tempered die wears its rune in the corner, lit when
                  // the roll actually landed on the tempered face so the
                  // trigger is readable at a glance.
                  if (runDie.custom)
                    Positioned(
                      top: 2,
                      right: 2,
                      child: _RuneMark(
                        rune: runDie.rune!,
                        face: runDie.temperedFace!,
                        tier: runDie.tier,
                        live: value != null && value == runDie.temperedFace,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            // Flexible + FittedBox: "d10 SPENT" must never wrap inside the
            // 64x80 chip, and at large system font sizes (1.3x) the label
            // scales down instead of overflowing the fixed-height chip.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.assigned && value != null
                      ? (widget.contribution != null
                            ? '+${widget.contribution} SPENT'
                            : 'd${def.size} SPENT')
                      : value != null && widget.maxed
                      ? 'd${def.size} MAX'
                      : 'd${def.size}',
                  maxLines: 1,
                  style: EmberText.micro.copyWith(
                    fontSize: 9,
                    color: glowMaxed ? EmberColors.gold : EmberColors.textDim,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThrownPainter extends CustomPainter {
  _ThrownPainter(this.face);
  final ui.Image face;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    face,
    Rect.fromLTWH(0, 0, face.width.toDouble(), face.height.toDouble()),
    Offset.zero & size,
    Paint()..filterQuality = FilterQuality.low,
  );
  @override
  bool shouldRepaint(_ThrownPainter old) => old.face != face;
}

/// Selection ring drawn around the die silhouette (not a rounded-rect box).
/// Die face content painted over the die art.
///
/// - Rolled: classic pips (dark, hot rim) per [_layouts] — except the d4,
///   which gets an engraved numeral like a real tetrahedral die: the square
///   pip arrangements (corner pips for 2–4) land outside the triangle
///   silhouette (owner screenshot 2026-07-24 — a pip floated off the die).
/// - Unrolled ([value] == null): a dim engraved size numeral, so pre-roll
///   tray dice and boon/shop/reward die cards read as dice, never as blank
///   cream shapes.
class _FacePainter extends CustomPainter {
  final int? value;
  final int sides;
  final bool maxed;
  final bool selected;
  final bool dimensional;
  final Color? ringColor;

  /// v0.4.3 P1: pip/numeral ink from the lit dice skin. Defaults to the
  /// original bone ink so every pre-skin call site paints unchanged.
  final Color ink;
  final bool inTray;
  _FacePainter({
    this.inTray = false,
    required this.value,
    required this.sides,
    this.maxed = false,
    this.selected = false,
    this.dimensional = false,
    this.ringColor,
    this.ink = _boneInk,
  });

  static const _boneInk = Color(0xFF241407);

  /// The d4 triangle's visual centroid sits below its bounding-box center;
  /// content drawn at the box center floats toward the apex.
  Offset _faceCenter(Size size) {
    final c = size.center(Offset.zero);
    return sides == 4 ? c + Offset(0, size.height * 0.11) : c;
  }

  Path _silhouette(Size size) {
    final w = size.width;
    final h = size.height;
    switch (sides) {
      case 4:
        return Path()
          ..moveTo(w * 0.50, h * 0.08)
          ..lineTo(w * 0.94, h * 0.88)
          ..lineTo(w * 0.06, h * 0.88)
          ..close();
      case 8:
        return Path()
          ..moveTo(w * 0.50, h * 0.06)
          ..lineTo(w * 0.86, h * 0.23)
          ..lineTo(w * 0.86, h * 0.77)
          ..lineTo(w * 0.50, h * 0.95)
          ..lineTo(w * 0.14, h * 0.77)
          ..lineTo(w * 0.14, h * 0.23)
          ..close();
      case 10:
      case 12:
        return Path()
          ..moveTo(w * 0.50, h * 0.05)
          ..lineTo(w * 0.89, h * 0.32)
          ..lineTo(w * 0.80, h * 0.82)
          ..lineTo(w * 0.50, h * 0.96)
          ..lineTo(w * 0.20, h * 0.82)
          ..lineTo(w * 0.11, h * 0.32)
          ..close();
      default:
        return Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.07, h * 0.07, w * 0.86, h * 0.86),
            Radius.circular(w * 0.09),
          ),
        );
    }
  }

  void _paintDimensionalLight(Canvas canvas, Size size) {
    if (!dimensional) return;
    final path = _silhouette(size);
    canvas.save();
    canvas.clipPath(path);
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x30100A16), Color(0x00000000), Color(0x36F08A2C)],
          stops: [0.0, 0.48, 1.0],
        ).createShader(rect),
    );
    // The d6 source is a flat rounded square. Two translucent planes painted
    // over its lower/right edges give it thickness without a duplicate Image
    // widget (the first prototype's duplicate cost ~1.6 paints/frame during
    // rapid interaction).
    if (sides == 6) {
      final lowerPlane = Path()
        ..moveTo(size.width * 0.09, size.height * 0.76)
        ..lineTo(size.width * 0.91, size.height * 0.76)
        ..lineTo(size.width * 0.84, size.height * 0.90)
        ..lineTo(size.width * 0.16, size.height * 0.90)
        ..close();
      canvas.drawPath(
        lowerPlane,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x0C60462E), Color(0x6660462E)],
          ).createShader(rect),
      );
      final rightPlane = Path()
        ..moveTo(size.width * 0.84, size.height * 0.12)
        ..lineTo(size.width * 0.91, size.height * 0.18)
        ..lineTo(size.width * 0.91, size.height * 0.76)
        ..lineTo(size.width * 0.84, size.height * 0.90)
        ..close();
      canvas.drawPath(rightPlane, Paint()..color = const Color(0x3860462E));
    }
    // Upper-left sculpted bevel catch-light + diagonal forged gloss sheen.
    final sheenPath = Path()
      ..moveTo(size.width * 0.14, size.height * 0.10)
      ..lineTo(size.width * 0.46, size.height * 0.10)
      ..lineTo(size.width * 0.18, size.height * 0.48)
      ..lineTo(size.width * 0.10, size.height * 0.36)
      ..close();
    canvas.drawPath(
      sheenPath,
      Paint()
        ..color = Colors.white.withValues(
          alpha: maxed
              ? 0.28
              : selected
              ? 0.22
              : 0.14,
        ),
    );
    // Facet crease lines for polyhedral d8/d10/d12 to sell 3D carved geometry.
    if (sides >= 8) {
      final crease = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..color = Colors.white.withValues(alpha: 0.18);
      canvas.drawLine(
        Offset(size.width * 0.50, size.height * 0.06),
        Offset(size.width * 0.22, size.height * 0.32),
        crease,
      );
      canvas.drawLine(
        Offset(size.width * 0.50, size.height * 0.06),
        Offset(size.width * 0.78, size.height * 0.32),
        crease,
      );
    }
    if (sides == 4 || sides == 6) {
      canvas.drawLine(
        Offset(size.width * 0.18, size.height * 0.82),
        Offset(size.width * 0.78, size.height * 0.88),
        Paint()
          ..strokeWidth = maxed ? 2.2 : 1.45
          ..color =
              (maxed
                      ? EmberColors.gold
                      : selected
                      ? EmberColors.ember
                      : const Color(0xFFFFD98A))
                  .withValues(alpha: maxed || selected ? 0.85 : 0.48),
      );
    }
    // Warm molten inner rim on maxed or selected dice.
    if (maxed || selected) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = (maxed ? EmberColors.gold : EmberColors.ember).withValues(
            alpha: 0.42,
          ),
      );
    }
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0xFF3C2515).withValues(alpha: 0.55),
    );
  }

  void _numeral(
    Canvas canvas,
    Size size,
    String text, {
    required Color color,
    Color? rim,
    required double fontSize,
    FontWeight weight = FontWeight.w800,
  }) {
    TextPainter tp(Color c) => TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: fontSize,
          fontWeight: weight,
          color: c,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final main = tp(color);
    final at = _faceCenter(size) - Offset(main.width / 2, main.height / 2);
    // Same treatment as the pips: a warm rim highlight under the dark ink.
    if (rim != null) tp(rim).paint(canvas, at + const Offset(0, 1.0));
    main.paint(canvas, at);
  }

  // Unit positions (-1..1) per value; classic pip arrangements, extended
  // symmetrically for 10–12.
  static const Map<int, List<Offset>> _layouts = {
    1: [Offset.zero],
    2: [Offset(-1, -1), Offset(1, 1)],
    3: [Offset(-1, -1), Offset.zero, Offset(1, 1)],
    4: [Offset(-1, -1), Offset(1, -1), Offset(-1, 1), Offset(1, 1)],
    5: [
      Offset(-1, -1),
      Offset(1, -1),
      Offset.zero,
      Offset(-1, 1),
      Offset(1, 1),
    ],
    6: [
      Offset(-1, -1),
      Offset(1, -1),
      Offset(-1, 0),
      Offset(1, 0),
      Offset(-1, 1),
      Offset(1, 1),
    ],
    7: [
      Offset(-1, -1),
      Offset(1, -1),
      Offset(-1, 0),
      Offset.zero,
      Offset(1, 0),
      Offset(-1, 1),
      Offset(1, 1),
    ],
    8: [
      Offset(-1, -1),
      Offset(0, -1),
      Offset(1, -1),
      Offset(-1, 0),
      Offset(1, 0),
      Offset(-1, 1),
      Offset(0, 1),
      Offset(1, 1),
    ],
    9: [
      Offset(-1, -1),
      Offset(0, -1),
      Offset(1, -1),
      Offset(-1, 0),
      Offset.zero,
      Offset(1, 0),
      Offset(-1, 1),
      Offset(0, 1),
      Offset(1, 1),
    ],
    10: [
      Offset(-1, -1),
      Offset(0, -1),
      Offset(1, -1),
      Offset(-1, -0.33),
      Offset(1, -0.33),
      Offset(-1, 0.33),
      Offset(1, 0.33),
      Offset(-1, 1),
      Offset(0, 1),
      Offset(1, 1),
    ],
    11: [
      Offset(-1, -1),
      Offset(0, -1),
      Offset(1, -1),
      Offset(-1, -0.33),
      Offset(1, -0.33),
      Offset.zero,
      Offset(-1, 0.33),
      Offset(1, 0.33),
      Offset(-1, 1),
      Offset(0, 1),
      Offset(1, 1),
    ],
    12: [
      Offset(-1, -1),
      Offset(0, -1),
      Offset(1, -1),
      Offset(-1, -0.33),
      Offset(0, -0.33),
      Offset(1, -0.33),
      Offset(-1, 0.33),
      Offset(0, 0.33),
      Offset(1, 0.33),
      Offset(-1, 1),
      Offset(0, 1),
      Offset(1, 1),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    _paintDimensionalLight(canvas, size);
    final v = value;
    if (v == null) {
      // Engraved stamp — dim and low-contrast, clearly "not rolled yet",
      // never mistakable for the bright rimmed pips of a rolled value.
      _numeral(
        canvas,
        size,
        // In the tray a faint 6 read as a rolled 6; on a card the number is
        // simply the die's size.
        inTray ? '?' : '$sides',
        color: ink.withValues(alpha: 0.34),
        fontSize: size.shortestSide * 0.34,
        weight: FontWeight.w700,
      );
      _paintRing(canvas, size);
      return;
    }
    // Pips stop being readable at a glance past six.
    if (sides == 4 || sides > 6) {
      _numeral(
        canvas,
        size,
        '$v',
        color: ink,
        rim: (maxed ? EmberColors.gold : const Color(0xFFFFD98A)).withValues(
          alpha: maxed ? 0.9 : 0.5,
        ),
        fontSize: size.shortestSide * 0.34,
      );
      _paintRing(canvas, size);
      return;
    }
    final pips = _layouts[v.clamp(1, 12)]!;
    final c = _faceCenter(size);
    // Conservative face area so pips stay inside every die silhouette
    // (d4 triangle is the tightest); dense values pack slightly smaller.
    final extent = size.shortestSide * (pips.length > 9 ? 0.20 : 0.17);
    final radius = size.shortestSide * (pips.length > 6 ? 0.045 : 0.06);
    final pip = Paint()..color = ink;
    final rim = Paint()
      ..color = (maxed ? EmberColors.gold : const Color(0xFFFFD98A)).withValues(
        alpha: maxed ? 0.9 : 0.5,
      );
    for (final o in pips) {
      final p = c + Offset(o.dx * extent, o.dy * extent);
      canvas.drawCircle(p + const Offset(0, 0.8), radius + 0.8, rim);
      canvas.drawCircle(p, radius, pip);
    }
    _paintRing(canvas, size);
  }

  void _paintRing(Canvas canvas, Size size) {
    if (ringColor == null) return;
    final center = size.center(Offset.zero);
    final r = size.shortestSide * 0.52;
    // Soft outer halo ring + crisp inner ring.
    canvas.drawCircle(
      center,
      r + 1.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..color = ringColor!.withValues(alpha: 0.28),
    );
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = ringColor!.withValues(alpha: 0.92),
    );
    // 4-point forged sparkle glint on maxed or selected dice.
    if (maxed || selected) {
      final gx = size.width * 0.84;
      final gy = size.height * 0.16;
      final sp = Paint()
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = (maxed ? const Color(0xFFFFF4C2) : EmberColors.gold)
            .withValues(alpha: 0.92);
      canvas.drawLine(Offset(gx - 4.2, gy), Offset(gx + 4.2, gy), sp);
      canvas.drawLine(Offset(gx, gy - 4.2), Offset(gx, gy + 4.2), sp);
    }
  }

  @override
  bool shouldRepaint(covariant _FacePainter old) =>
      old.value != value ||
      old.sides != sides ||
      old.maxed != maxed ||
      old.selected != selected ||
      old.dimensional != dimensional ||
      old.ringColor != ringColor ||
      old.ink != ink;
}

// ---------------------------------------------------------------------------
/// Small titled card container (shop slots, event options, panels).
/// Charcoal slab, chamfered corners, faint warm light along the bottom edge.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  /// Frame colour, for the few panels that should outrank the rest.
  final Color? accent;
  const Panel({
    super.key,
    this.accent,
    required this.child,
    this.padding = const EdgeInsets.all(Space.l),
    this.color,
  });
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PanelPainter(color ?? EmberColors.surface, accent),
    child: Padding(padding: padding, child: child),
  );
}

class _PanelPainter extends CustomPainter {
  final Color color;
  final Color? accent;
  _PanelPainter(this.color, [this.accent]);

  @override
  void paint(Canvas canvas, Size size) {
    const c = 10.0;
    final path = Path()
      ..moveTo(c, 0)
      ..lineTo(size.width - c, 0)
      ..lineTo(size.width, c)
      ..lineTo(size.width, size.height - c)
      ..lineTo(size.width - c, size.height)
      ..lineTo(c, size.height)
      ..lineTo(0, size.height - c)
      ..lineTo(0, c)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(color, Colors.black, 0.18)!,
            color,
            Color.lerp(color, EmberColors.ember, 0.06)!,
          ],
          stops: const [0.0, 0.6, 1.0],
        ).createShader(Offset.zero & size)
        ..color = color.withValues(alpha: 0.94),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = accent == null ? 1.3 : 2
        ..color = accent ?? EmberColors.line,
    );
    // Warm hairline along the bottom (lit-from-below rule).
    canvas.drawLine(
      Offset(c + 2, size.height - 1),
      Offset(size.width - c - 2, size.height - 1),
      Paint()
        ..strokeWidth = 1.2
        ..color = EmberColors.ember.withValues(alpha: 0.18),
    );
  }

  @override
  bool shouldRepaint(covariant _PanelPainter old) => old.color != color;
}

void showFlash(BuildContext context, String msg) {
  // C2-01: inside the game shell the toast is the top-anchored, tap-through
  // pill (flash_toast.dart). The SnackBar below is only the fallback for a
  // context with no host.
  final host = FlashToastHost.maybeOf(context);
  if (host != null) {
    host.show(msg);
    return;
  }
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      // TalkBack (v0.19.0): a live region speaks the toast the moment it
      // appears — heals, forges, surge rerolls, invalid-move reasons all
      // reach screen-reader players without stealing focus.
      content: Semantics(
        liveRegion: true,
        child: Text(msg, style: EmberText.body),
      ),
      backgroundColor: EmberColors.raised,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(milliseconds: 1400),
    ),
  );
}

/// The corner mark on a tempered die: rune initial over its face number.
/// Decoration only — DieChip's Semantics label already speaks both.
class _RuneMark extends StatelessWidget {
  final String rune;
  final int face;
  final int tier;
  final bool live;
  const _RuneMark({
    required this.rune,
    required this.face,
    required this.live,
    this.tier = 1,
  });

  static const Map<String, Color> _colors = {
    'blade': EmberColors.hp,
    'aegis': EmberColors.block,
    'surge': EmberColors.gold,
    'echo': EmberColors.ember,
  };

  @override
  Widget build(BuildContext context) {
    final color = _colors[rune] ?? EmberColors.ember;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
      decoration: BoxDecoration(
        color: live
            ? color.withValues(alpha: 0.92)
            : const Color(0xFF17110A).withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        // v0.155.0: a deepened mark wears a plus — 'B3+' reads at a glance
        // without widening the corner chip.
        '${runeName(rune)[0]}$face${tier >= 2 ? '+' : ''}',
        style: EmberText.micro.copyWith(
          fontSize: 8,
          height: 1.1,
          color: live ? const Color(0xFF17110A) : color,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ScrollComfort (v0.174.0 The Honest Fold). Every scrolling surface tells the
// truth about what lies past the fold: a soft ember-dark fade at the bottom
// while more content waits below, and at the top once you have scrolled past
// it. No scrollbar chrome, no bounce tricks — just the world dimming where it
// continues. Purely visual (IgnorePointer); listens to the child scrollable's
// own notifications, so it owns no controller and changes no scroll physics.
// ---------------------------------------------------------------------------
class ScrollComfort extends StatefulWidget {
  final Widget child;

  /// Fade color; defaults to the scaffold background so the fade reads as
  /// the room's darkness, not an overlay.
  final Color? color;
  const ScrollComfort({required this.child, this.color, super.key});
  @override
  State<ScrollComfort> createState() => _ScrollComfortState();
}

class _ScrollComfortState extends State<ScrollComfort> {
  bool _above = false; // content scrolled past, above the fold
  bool _below = false; // content still waiting below

  bool _read(ScrollMetrics m) {
    // Horizontal scrollables inside (wardrobe chip rows) are not ours.
    if (m.axis != Axis.vertical) return false;
    final above = m.extentBefore > 2;
    final below = m.extentAfter > 2;
    if (above != _above || below != _below) {
      // A scroll can start INSIDE layout: when the content shrinks under a
      // scrolled position, the viewport's applyContentDimensions sends the
      // position ballistic and the start notification lands here mid-frame.
      // setState then would rebuild during layout (a debug assertion, a
      // one-frame lag in release). Defer to after the frame in that case.
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted) _read(m);
        });
        return false;
      }
      setState(() {
        _above = above;
        _below = below;
      });
    }
    return false;
  }

  Widget _fade({required bool top, required bool on, required Color c}) {
    return Positioned(
      left: 0,
      right: 0,
      top: top ? 0 : null,
      bottom: top ? null : 0,
      height: 32,
      child: IgnorePointer(
        child: AnimatedOpacity(
          key: ValueKey(top ? 'scroll-fade-top' : 'scroll-fade-bottom'),
          opacity: on ? 1 : 0,
          duration: const Duration(milliseconds: 160),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: top ? Alignment.topCenter : Alignment.bottomCenter,
                end: top ? Alignment.bottomCenter : Alignment.topCenter,
                colors: [c.withValues(alpha: 0.9), c.withValues(alpha: 0)],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color ?? EmberColors.bg;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _read(n.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _read(n.metrics),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            widget.child,
            _fade(top: true, on: _above, c: c),
            _fade(top: false, on: _below, c: c),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The lazy walk (Wardrobe Lift, generalized). ListView(children:) inflates
// lazily, so a GlobalKey anchor far from the viewport has NO context until
// the list is scrolled near it — ensureVisible alone can't reach it. Walk
// toward the anchor viewport by viewport (linear steps read as ONE glide;
// chained eased steps make a saw-tooth velocity), then hand off to
// ensureVisible for the eased settle. Walks both directions.
// ---------------------------------------------------------------------------
Future<void> walkToAnchor(
  ScrollController scroll,
  GlobalKey anchor, {
  double alignment = 0,
  bool preferUp = false,
}) async {
  const step = 1200.0;
  var down = !preferUp;
  var flipped = false;
  for (var i = 0; i < 48 && anchor.currentContext == null; i++) {
    if (!scroll.hasClients) return;
    final max = scroll.position.maxScrollExtent;
    final atEdge = down ? scroll.offset >= max : scroll.offset <= 0;
    if (atEdge) {
      if (flipped) return; // walked the whole list both ways: give up
      flipped = true;
      down = !down;
      continue;
    }
    final target = down
        ? math.min(scroll.offset + step, max)
        : math.max(scroll.offset - step, 0.0);
    await scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 70),
      curve: Curves.linear,
    );
  }
  final ctx = anchor.currentContext;
  if (ctx == null || !ctx.mounted) return;
  await Scrollable.ensureVisible(
    ctx,
    alignment: alignment,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOutCubic,
  );
}
