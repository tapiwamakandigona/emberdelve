// lib/ui/screens/combat/fx.dart — part of screens.dart (see library header there).
// Transient combat FX records: ghosts, pulses, contact fx, call-outs, damage pops.
// Extracted from combat_screen.dart 2026-07-26 (remaining-work §7);
// mechanical, behaviour-preserving. Same library: private access is
// unchanged and no public API moved.
part of '../../screens.dart';

/// LFP-2a: one in-flight assign ghost (die → verb button).
class _Ghost {
  final int id;
  final Offset from;
  final Offset to;
  final int value;
  final String action; // 'attack' | 'block'
  const _Ghost(this.id, this.from, this.to, this.value, this.action);
}

/// LFP-2a: pulses its child (1.0 → ~1.07 → 1.0) every time [token] changes —
/// the verb button visibly "receives" the die. token 0 renders statically so
/// nothing pulses on first build.
class _Pulse extends StatelessWidget {
  final int token;
  final Widget child;
  const _Pulse({required this.token, required this.child});
  @override
  Widget build(BuildContext context) {
    if (token == 0) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey('pulse-$token'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
      builder: (context, f, c) =>
          Transform.scale(scale: 1.0 + math.sin(f * math.pi) * 0.07, child: c),
      child: child,
    );
  }
}

/// One transient combat call-out (combo, burn tick, exact-kill, overkill).
/// One transient stage contact effect (weapon smear, claw rake, guard arc).
enum _FxKind { slash, claws, guard, blood, cleanCut }

class _Fx {
  final int id;
  final _FxKind kind;
  final bool onPlayer;
  final Color color;

  /// v0.183.0: contact shape for slash/claws (null → legacy default).
  final ContactShape? shape;

  /// v0.183.0: blood bursts only — damage / max HP, ichor family, spray seed.
  final double severity;
  final Ichor ichor;
  final int seed;
  const _Fx(
    this.id,
    this.kind, {
    required this.onPlayer,
    required this.color,
    this.shape,
    this.severity = 0.0,
    this.ichor = Ichor.blood,
    this.seed = 0,
  });
}

/// Where a call-out is drawn (C0-03 + C1-02, one lane rule): the stage's
/// planned slots above the actors' heads, or the tray lane — the strip
/// between the player's HP bar and the dice.
enum _NoteLane { stage, tray }

class _Note {
  final int id;
  final String text;
  final Color color;
  final IconData? icon;
  final bool onEnemy; // home lane: the stage (foe events), not the tray
  final Duration life; // LFP-5: 1s while fast-forwarding, 2s otherwise

  /// Lane and slot, fixed for the note's whole life so it never jumps when
  /// another note expires (experimental loop C0-03).
  final _NoteLane lane;
  final int slot;

  /// Last resort only: no slot anywhere fits this call-out at the 12 sp
  /// floor, so it is drawn best-effort in the tray lane (never expected on a
  /// supported phone; pinned by test/callout_lane_test.dart).
  final bool squeezed;

  /// Set once the note has been on screen long enough to read; from then on
  /// it yields its slot to a waiting call-out (C1-02 queue).
  bool readable = false;
  _Note(
    this.id,
    this.text,
    this.color,
    this.icon, {
    required this.onEnemy,
    this.life = const Duration(milliseconds: 2000),
    this.lane = _NoteLane.tray,
    this.slot = 0,
    this.squeezed = false,
  });
}

/// A call-out waiting for a free slot (C1-02: a burst on a small phone plays
/// one after another instead of shrinking or stacking).
class _NoteRequest {
  final String text;
  final Color color;
  final IconData? icon;
  final bool onEnemy;
  final Duration life;
  const _NoteRequest(
    this.text,
    this.color,
    this.icon, {
    required this.onEnemy,
    required this.life,
  });
}

/// A long-press / spoken explanation (C1-02): help the player asked for (or
/// is being taught), shown as an opaque pill that wraps — never squeezed into
/// a one-line call-out slot.
class _Help {
  final int id;
  final String text;
  final Color color;
  final IconData? icon;
  final Duration life;
  const _Help(this.id, this.text, this.color, this.icon, {required this.life});
}

/// One floating damage number's spawn record.
class _Pop {
  final int id;
  final int amount;
  final bool onPlayer;
  final bool blocked;

  /// Lane among numbers alive on the same side at spawn (0 = the planned
  /// zone); fixed for life (experimental loop C0-03).
  final int lane;
  _Pop(
    this.id,
    this.amount, {
    required this.onPlayer,
    required this.blocked,
    this.lane = 0,
  });
}
