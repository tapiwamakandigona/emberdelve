part of '../screens.dart';

class _DraftGuide extends StatelessWidget {
  const _DraftGuide(this.c, this.offers);
  final GameController c;
  final List<String> offers;
  @override
  Widget build(BuildContext context) {
    final sim = c.sim!;
    final pool = sim.player['dice'] as List;
    final awake = c.hunt?.awake == true;
    return TextButton.icon(
      key: const ValueKey('compare-offers'),
      icon: const Icon(Icons.auto_awesome, size: 17),
      label: Text('Compare combos • ${pool.length} dice'),
      onPressed: () {
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: EmberColors.bg,
          builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Build your hand', style: EmberText.h2),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const Text(
                    'How often would the new die match one or two of your dice on the opening roll? Triples ignite the enemy.',
                    style: EmberText.bodyDim,
                  ),
                  for (final id in offers) ...[
                    const SizedBox(height: 12),
                    _fitCard(id, draftFit(sim, id)),
                  ],
                  const SizedBox(height: 14),
                  if (awake)
                    Text(switch (c.hunt!.relic) {
                      Oath.moth =>
                        'Cinder Moth • Chase triples to fuel free rerolls.',
                      Oath.shield =>
                        'Mirror Shell • A strong block die can earn more block next turn.',
                      Oath.fang =>
                        'Glass Fang • Attack dice can press through broken guard.',
                    }, style: EmberText.body),
                  const SizedBox(height: 8),
                  const Text(
                    'Pair includes triples. These chances describe a fresh roll before rerolls. Close to choose.',
                    style: EmberText.bodyDim,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _fitCard(String id, Fit fit) {
    final def = dieDef(id);
    return Panel(
      child: Row(
        children: [
          DieChip(id, skin: c.activeRunSkin),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(def.name, style: EmberText.body),
                Text(dieFacts(def), style: EmberText.bodyDim),
                _bar('Pair', fit.pair, EmberColors.gold),
                _bar('Triple', fit.triple, EmberColors.ember),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(String label, double p, Color color) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: EmberText.bodyDim)),
            Text(
              '${(p * 100).round()}%',
              style: EmberText.label.copyWith(color: color),
            ),
          ],
        ),
        LinearProgressIndicator(
          value: p,
          color: color,
          backgroundColor: EmberColors.line,
        ),
      ],
    ),
  );
}
