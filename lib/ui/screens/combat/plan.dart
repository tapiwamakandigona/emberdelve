part of '../../screens.dart';

extension _PlanCombat on _CombatScreenState {
  Future<void> _openPlan() async {
    final sim = widget.c.sim;
    if (sim == null ||
        sim.player['rolled'] == null ||
        _busy ||
        _playingPlan ||
        _rerollMode ||
        _encounterOver ||
        widget.c.tour.running) {
      return;
    }
    final oath = widget.c.hunt;
    final plan = BattlePlan(sim,
        charged: oath?.charged ?? 0, chargeBonus: oath?.bonus ?? 0);
    final play = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: EmberColors.bg,
      builder: (_) => _PlanSheet(plan, widget.c.hunt),
    );
    if (play != true ||
        !mounted ||
        _busy ||
        widget.c.sim != sim ||
        plan.stamp != sim.stateHash()) {
      return;
    }
    _ui(() => _playingPlan = true);
    try {
      for (final move in plan.moves) {
        if (!mounted ||
            _busy ||
            _encounterOver ||
            widget.c.sim != sim ||
            sim.phase != 'player_turn' ||
            sim.player['rolled'] == null) {
          break;
        }
        _ui(() => selected = move.die);
        if (!Motion.instance.reduced) {
          await _sleep(const Duration(milliseconds: 160));
        }
        if (!mounted || widget.c.sim != sim) break;
        if (move.action == 'keep') {
          _keep(move.die);
          if (!Motion.instance.reduced) {
            await _sleep(const Duration(milliseconds: 160));
          }
        } else if (move.action == 'block') {
          _block();
          if (!Motion.instance.reduced) {
            await _sleep(const Duration(milliseconds: 230));
          }
        } else {
          await _attack();
        }
      }
    } finally {
      if (mounted) _ui(() => _playingPlan = false);
    }
  }
}

class _PlanSheet extends StatefulWidget {
  const _PlanSheet(this.plan, this.hunt);
  final Hunt? hunt;
  final BattlePlan plan;
  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  BattlePlan get p => widget.plan;
  Widget _choice(int die, String verb) {
    final amount = p.value(die, verb);
    final attack = verb == 'attack';
    final tint = attack ? EmberColors.gold : EmberColors.block;
    return Expanded(
      child: OutlinedButton(
        key: ValueKey('plan-$die-$verb'),
        style: OutlinedButton.styleFrom(
          foregroundColor: tint,
          padding: const EdgeInsets.symmetric(horizontal: 3),
          minimumSize: const Size(0, 46),
        ),
        onPressed: amount == null
            ? null
            : () => setState(() => p.add(die, verb)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('${attack ? "Hit" : "Block"} ${amount ?? "—"}', maxLines: 1),
        ),
      ),
    );
  }

  Widget _keepChoice(int die) {
    final echo = p.keepValue(die);
    return Expanded(
      child: OutlinedButton(
        key: ValueKey('plan-$die-keep'),
        style: OutlinedButton.styleFrom(
          foregroundColor: _tide,
          padding: const EdgeInsets.symmetric(horizontal: 3),
          minimumSize: const Size(0, 46),
        ),
        onPressed: echo == null
            ? null
            : () => setState(() => p.add(die, 'keep')),
        child: FittedBox(child: Text('Keep ${echo == null ? "—" : "+$echo"}')),
      ),
    );
  }

  Widget _row(int die) {
    final index = p.moves.indexWhere((m) => m.die == die);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            SizedBox(width: 34, child: Text('#$die', style: EmberText.micro)),
            Container(
              alignment: Alignment.center,
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: EmberColors.textPrimary,
                borderRadius: BorderRadius.circular(9),
                border: const Border(
                  bottom: BorderSide(color: Color(0xffb38d62), width: 4),
                ),
              ),
              child: Text(
                '${p.dice[die - 1]}',
                style: EmberText.h2.copyWith(color: EmberColors.bg),
              ),
            ),
            const SizedBox(width: 10),
            if (index >= 0)
              Expanded(
                child: Text(
                  ' ${index + 1}.  ${p.moves[index].action.toUpperCase()}  +${p.moves[index].value}',
                  style: EmberText.label.copyWith(color: EmberColors.gold),
                ),
              )
            else if (p.spent(die))
              Expanded(
                child: Text(
                  (p.hand.player['assigned'] as Map)['$die'] == 'keep'
                      ? tr(context, 'Kept for next turn')
                      : 'Already spent',
                  style: EmberText.micro,
                ),
              )
            else ...[
              _choice(die, 'attack'),
              const SizedBox(width: 6),
              _choice(die, 'block'),
              if (keepCap(p.hand) > 0) ...[
                const SizedBox(width: 6),
                _keepChoice(die),
              ],
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keys =
        ((p.initial['run'] as Map?)?['keystones'] as List?)?.cast<String>() ??
        const <String>[];
    final start = (p.initial['player'] as Map)['hp'];
    final enemy = p.initial['enemy'] as Map;
    final message = p.kills
        ? 'Finishing blow • no reply'
        : p.finished
        ? 'Your attack ends the run'
        : p.afterHp <= 0
        ? 'Fatal if you end now'
        : p.endFoeHp <= 0
        ? 'Victory on their turn'
        : 'After turn   You ${p.afterHp}  /  Foe ${p.endFoeHp} HP';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(child: Text('Battle plan', style: EmberText.h2)),
                IconButton(
                  tooltip: 'Cancel plan',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (widget.hunt?.wild == true)
              _WildPlan(widget.hunt!, p),
            if (keys.isEmpty)
              const Text(
                'Choose an order. Play to spend the dice.',
                style: EmberText.body,
              )
            else
              Row(
                children: [
                  CustomPaint(
                    size: const Size.square(36),
                    painter: _Insignia(keys.first),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${keystoneDef(keys.first).name}  •  ${keys.first == "living_bastion" ? "${p.carried} block carries over" : "+${p.keystoneBonus} included"}',
                      style: EmberText.body.copyWith(color: EmberColors.gold),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            Panel(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Text(
                    '${enemy["name"]}   ${enemy["hp"]} → ${p.foeHp} HP',
                    style: EmberText.label,
                  ),
                  if ((enemy['block'] as int? ?? 0) > 0)
                    Text(
                      tr(
                        context,
                        'Guard {a} → {b} • gone when their turn starts',
                        args: {'a': enemy['block'] as int, 'b': p.foeGuard},
                      ),
                      key: const ValueKey('plan-guard'),
                      style: EmberText.label.copyWith(color: EmberColors.block),
                    ),
                  Text(
                    // The same moment as the line below it: after their reply.
                    p.kills || p.finished
                        ? 'You   $start → ${p.life} HP    •    ${p.shield} block'
                        : 'You   $start → ${math.max(0, p.afterHp)} HP after their turn    •    ${p.shield} block',
                    style: EmberText.body,
                  ),
                  const SizedBox(height: 6),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      message,
                      key: const ValueKey('plan-outcome'),
                      style: EmberText.label.copyWith(
                        color: p.afterHp <= 0
                            ? EmberColors.danger
                            : EmberColors.gold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 1; i <= p.dice.length; i++) _row(i),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: p.moves.isEmpty ? null : () => setState(p.undo),
                  icon: const Icon(Icons.undo),
                  label: const Text('Undo'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: EmberColors.ember,
                      foregroundColor: EmberColors.bg,
                      minimumSize: const Size(0, 50),
                    ),
                    onPressed: p.moves.isEmpty
                        ? null
                        : () => Navigator.pop(context, true),
                    child: Text(
                      'Play ${p.moves.length} ${p.moves.length == 1 ? "move" : "moves"}',
                    ),
                  ),
                ),
              ],
            ),
            const Text(
              'You still choose when to end the turn.',
              style: EmberText.micro,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
