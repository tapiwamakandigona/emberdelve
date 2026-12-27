// lib/ui/screens/combat/drag.dart — part of screens.dart.
// Drag a die to spend it: onto the foe (or Attack) to strike, onto the delver
// (or Block) to guard, onto Keep to hold it. One move instead of two taps.
// Tapping a die and then a verb works exactly as before.
part of '../../screens.dart';

extension _CombatDieDrag on _CombatScreenState {
  /// Makes [child] (die [i], showing [chip]) draggable while it can be spent.
  Widget _dragDie(_Hud h, int i, double scale, Widget child, DieChip chip) {
    final free =
        h.rolled != null &&
        h.assigned['$i'] == null &&
        !_rerollMode &&
        !_encounterOver;
    final lifted = Material(
      type: MaterialType.transparency,
      child: Transform.scale(scale: 1.12, child: _trayChip(scale, chip)),
    );
    void start() => _dragStart(i);
    void move(DragUpdateDetails d) => _dragOver(i, d.globalPosition);
    void end(DraggableDetails d) => _dragEnd(i);
    // A folded tray scrolls under the thumb, so there a die is lifted by
    // holding it for a moment first.
    return h.trayScrolls
        ? LongPressDraggable<int>(
            key: ValueKey('drag-die-$i'),
            data: i,
            delay: const Duration(milliseconds: 180),
            maxSimultaneousDrags: free ? 1 : 0,
            feedback: lifted,
            onDragStarted: start,
            onDragUpdate: move,
            onDragEnd: end,
            child: child,
          )
        : Draggable<int>(
            key: ValueKey('drag-die-$i'),
            data: i,
            maxSimultaneousDrags: free ? 1 : 0,
            feedback: lifted,
            onDragStarted: start,
            onDragUpdate: move,
            onDragEnd: end,
            child: child,
          );
  }

  void _dragStart(int die) {
    Haptics.light();
    _dragRoll = _rollGen;
    _dragVerb.value = 'none';
    _ui(() => selected = die);
    widget.c.tourMoment(TourMoment.diePicked);
  }

  void _dragOver(int die, Offset at) {
    final verb = _verbAt(at) ?? 'none';
    if (verb != _dragVerb.value) {
      if (verb != 'none') Haptics.light();
      _dragVerb.value = verb;
    }
  }

  void _dragEnd(int die) {
    final verb = _dragVerb.value;
    _dragVerb.value = null;
    if (!mounted || verb == null || verb == 'none') return;
    final h = _hud(context);
    // The hand may have moved on under a slow finger (turn over, foe down).
    if (h == null ||
        _encounterOver ||
        _rerollMode ||
        _dragRoll != _rollGen ||
        h.rolled == null ||
        h.assigned['$die'] != null) {
      return;
    }
    if (verb == 'keep') {
      final kept = h.assigned.values.where((v) => v == 'keep').length;
      if (kept < keepCap(widget.c.sim!)) _keep(die);
      return;
    }
    if (_assignPreview(h.player, h.enemy, die, verb) < 0) {
      _note(
        tr(context, verb == 'attack' ? 'BLOCK ONLY' : 'ATTACK ONLY'),
        color: EmberColors.textDim,
        icon: Icons.do_not_disturb_alt,
      );
      return;
    }
    selected = die;
    verb == 'attack' ? _attack() : _block();
  }

  Rect? _boxOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// The delver stands left and the foe right, so the stage splits in two.
  String? _verbAt(Offset at) {
    if (_boxOf(_attackKey)?.contains(at) ?? false) return 'attack';
    if (_boxOf(_blockKey)?.contains(at) ?? false) return 'block';
    if (_keeps && (_boxOf(_keepKey)?.contains(at) ?? false)) return 'keep';
    final stage = _boxOf(_shakeKey);
    if (stage == null || !stage.contains(at)) return null;
    return at.dx < stage.center.dx ? 'block' : 'attack';
  }

  /// Where a lifted die can land. Nothing is built until one is lifted.
  Widget _dropZones() => ValueListenableBuilder<String?>(
    valueListenable: _dragVerb,
    builder: (context, verb, _) {
      final stage = _boxOf(_shakeKey);
      final root = _rootKey.currentContext?.findRenderObject() as RenderBox?;
      final h = verb == null ? null : _hud(context);
      final die = selected;
      if (h == null || die == null || stage == null || root == null) {
        return const SizedBox.shrink();
      }
      final area = root.globalToLocal(stage.topLeft) & stage.size;
      Widget zone(String action) {
        final hit = action == 'attack';
        if (h.assigned['$die'] != null ||
            _assignPreview(h.player, h.enemy, die, action) < 0) {
          return const SizedBox.expand();
        }
        final color = hit ? EmberColors.danger : EmberColors.block;
        final on = verb == action;
        return AnimatedContainer(
          key: ValueKey('drop-$action${on ? '-on' : ''}'),
          duration: Motion.instance.reduced
              ? Duration.zero
              : const Duration(milliseconds: 90),
          margin: const EdgeInsets.all(Space.xs),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: color.withValues(alpha: on ? .20 : .05),
            border: Border.all(
              color: color.withValues(alpha: on ? .95 : .40),
              width: on ? 2.5 : 1.2,
            ),
          ),
        );
      }

      return Stack(
        children: [
          Positioned.fromRect(
            rect: area,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: zone('block')),
                    Expanded(child: zone('attack')),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
