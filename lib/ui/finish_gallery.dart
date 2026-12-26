import 'package:flutter/material.dart';
import '../data/finishes.dart';
import '../game/controller.dart';
import '../meta/store_service.dart';
import 'theme.dart';
import 'widgets.dart';

class FinishGallery extends StatelessWidget {
  const FinishGallery(this.c, {super.key});
  final GameController c;
  @override
  Widget build(BuildContext context) {
    final store = StoreService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([c, store?.tick]),
      builder: (ctx, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('The Glassworks', style: EmberText.h2),
          const Text(
            'Two permanent finishes per pack. Wearing one overrides all delver skins until removed. Rolls and abilities stay the same.',
            style: EmberText.bodyDim,
          ),
          for (final entry in finishPacks.entries) ...[
            const SizedBox(height: 12),
            _pack(ctx, entry.key, store),
          ],
          if (c.finish != null)
            TextButton(
              onPressed: () => _wear(ctx, null),
              child: const Text('Use my regular dice skins'),
            ),
          if (store?.packMessage != null)
            Text(store!.packMessage!, style: EmberText.bodyDim),
          if (store != null &&
              (store.salesEnabled || c.finishPacksOwned.isNotEmpty))
            TextButton(
              onPressed: store.restorePacks,
              child: const Text('Restore dice packs'),
            ),
        ],
      ),
    );
  }

  Future<void> _wear(BuildContext context, String? id) async {
    try {
      await c.wearFinish(id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save that finish.')),
        );
      }
    }
  }

  Widget _pack(BuildContext context, String id, StoreService? store) {
    final pack = finishPacks[id]!;
    final owned = c.finishPacksOwned.contains(id);
    final price = store?.prices[id];
    final pending = store?.pendingPacks.contains(id) == true;
    final active = store?.salesEnabled == true;
    final color = Color(finishes[pack.skins.first]!.bodyArgb);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(color.withValues(alpha: .15), EmberColors.surface),
            EmberColors.bg,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(pack.name, style: EmberText.h2.copyWith(color: color)),
            const SizedBox(height: 8),
            for (final skin in pack.skins)
              Semantics(
                label: finishes[skin]!.name,
                child: Row(
                  children: [
                    SizedBox(
                      width: 80,
                      child: FittedBox(
                        child: Row(
                          children: [
                            DieChip('d6', skin: skin, value: 5),
                            DieChip('d8', skin: skin, value: 8),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(finishes[skin]!.name, style: EmberText.body),
                    ),
                    if (owned)
                      TextButton(
                        onPressed: c.finish == skin
                            ? null
                            : () => _wear(context, skin),
                        child: Text(c.finish == skin ? 'Worn' : 'Wear'),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (owned)
              const Text('Owned • Both finishes', style: EmberText.bodyDim)
            else if (!active)
              const Text(
                'Preview only • Not for sale',
                style: EmberText.bodyDim,
              )
            else if (pending)
              const Text(
                'Awaiting store confirmation',
                style: EmberText.bodyDim,
              )
            else if (price == null)
              const Text('Unavailable on this store', style: EmberText.bodyDim)
            else
              FilledButton(
                onPressed:
                    store!.pendingPacks.isNotEmpty ||
                        store.state == ForgeStoreState.pending
                    ? null
                    : () => store.buyPack(id),
                child: Text('Buy both • $price once'),
              ),
          ],
        ),
      ),
    );
  }
}
