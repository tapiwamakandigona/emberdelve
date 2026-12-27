// lib/ui/quiet.dart — the fire burns low when nobody is looking.
//
// Embers, breathing fighters, the logo and the map pulse repaint sixty times
// a second for as long as their screen is up. That is worth it while someone
// plays and pure heat while the phone lies on a table. After [after] without
// a touch every loop below this widget holds its frame; the next touch, key
// press or change in the game starts them again on the same frame.
//
// With a screen reader on, taps arrive without a pointer, so it never rests.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class QuietWhenIdle extends StatefulWidget {
  const QuietWhenIdle({
    super.key,
    required this.child,
    this.wake,
    this.after = const Duration(seconds: 25),
  });
  final Widget child;

  /// Anything that must wake the screen besides a touch (the game itself).
  final Listenable? wake;
  final Duration after;

  @override
  State<QuietWhenIdle> createState() => _QuietWhenIdleState();
}

class _QuietWhenIdleState extends State<QuietWhenIdle> {
  Timer? _timer;
  bool _resting = false;

  @override
  void initState() {
    super.initState();
    widget.wake?.addListener(_touch);
    HardwareKeyboard.instance.addHandler(_key);
    _arm();
  }

  @override
  void didUpdateWidget(QuietWhenIdle old) {
    super.didUpdateWidget(old);
    if (old.wake == widget.wake) return;
    old.wake?.removeListener(_touch);
    widget.wake?.addListener(_touch);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.wake?.removeListener(_touch);
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  bool _key(KeyEvent _) {
    _touch();
    return false;
  }

  void _arm() {
    _timer?.cancel();
    _timer = Timer(widget.after, () {
      if (!mounted || MediaQuery.accessibleNavigationOf(context)) return;
      setState(() => _resting = true);
    });
  }

  void _touch() {
    _arm();
    if (_resting && mounted) setState(() => _resting = false);
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _touch(),
    onPointerSignal: (_) => _touch(),
    child: TickerMode(enabled: !_resting, child: widget.child),
  );
}
