// lib/ui/tap_guard.dart — two small guards against taps the player never
// meant. Buttons on neighbouring screens share the thumb's spot, so a fast
// tapper used to walk straight through a death, a summary and a boon pick.
import 'dart:async';
import 'package:flutter/material.dart';
import 'motion.dart';

/// Holds its child inert while the screen lands, easing it in so the wait
/// reads as an entrance.
class SettleGate extends StatelessWidget {
  const SettleGate({
    super.key,
    required this.child,
    this.time = const Duration(milliseconds: 800),
  });
  final Widget child;
  final Duration time;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: time,
    child: child,
    builder: (_, v, child) => AbsorbPointer(
      absorbing: v < 1,
      child: Opacity(
        opacity: Motion.instance.reduced ? 1 : .4 + .6 * v,
        child: child,
      ),
    ),
  );
}

/// A tap that costs something asks once more, in the button itself. The
/// second tap counts after [hold], so a double tap never confirms.
class ConfirmTap extends StatefulWidget {
  const ConfirmTap({
    super.key,
    required this.builder,
    required this.onConfirmed,
    this.hold = const Duration(milliseconds: 550),
    this.window = const Duration(milliseconds: 3500),
  });
  final Widget Function(BuildContext context, bool armed, VoidCallback tap)
  builder;
  final VoidCallback onConfirmed;
  final Duration hold, window;
  @override
  State<ConfirmTap> createState() => _ConfirmTapState();
}

class _ConfirmTapState extends State<ConfirmTap> {
  Timer? _off;
  Timer? _ready;
  bool _armed = false, _open = false;

  void _tap() {
    if (_open) {
      _reset();
      widget.onConfirmed();
      return;
    }
    if (_armed) return;
    setState(() => _armed = true);
    _ready = Timer(widget.hold, () => _open = true);
    _off = Timer(widget.window, () {
      if (mounted) setState(_reset);
    });
  }

  void _reset() {
    _ready?.cancel();
    _off?.cancel();
    _armed = _open = false;
  }

  @override
  void dispose() {
    _ready?.cancel();
    _off?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _armed, _tap);
}
