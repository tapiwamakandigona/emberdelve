// lib/ui/screens/bounties_screen.dart — Hearth Bounties (Quests) screen.
// Bite-sized progression quests that reward Embers with zero FOMO timers.
import 'package:flutter/material.dart';

import '../../audio/audio_service.dart';
import '../../game/controller.dart';
import '../../sim/bounties.dart';
import '../fx.dart';
import '../haptics.dart';
import '../theme.dart';
import '../widgets.dart';

class BountiesScreen extends StatelessWidget {
  final GameController c;
  const BountiesScreen(this.c, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final m = c.meta;
        final stats = m.bountyStats;
        final claimed = m.claimedBounties;
        final readyCount = claimableBounties(stats, claimed).length;
        return Scaffold(
          backgroundColor: EmberColors.bg,
          body: Stack(
            fit: StackFit.expand,
            children: [
              const Vignette(strength: 0.48),
              const EmberDrift(count: 18, opacity: 0.65),
              SafeArea(
                child: ContentClamp(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Space.m,
                          Space.m,
                          Space.l,
                          Space.s,
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_back,
                                color: EmberColors.textPrimary,
                              ),
                              onPressed: () {
                                AudioService.instance?.playSfx('ui_back');
                                Navigator.of(context).pop();
                              },
                            ),
                            const SizedBox(width: Space.xs),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Quests', style: EmberText.h1),
                                  Text(
                                    readyCount > 0
                                        ? '$readyCount reward${readyCount == 1 ? '' : 's'} ready to claim!'
                                        : 'Play delves & tavern games to earn bonus Embers.',
                                    style: EmberText.micro.copyWith(
                                      color: readyCount > 0
                                          ? EmberColors.gold
                                          : EmberColors.textDim,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ResourcePip(
                              Icons.local_fire_department,
                              EmberColors.ember,
                              m.embers,
                              'EMBERS',
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            Space.l,
                            Space.s,
                            Space.l,
                            Space.xl,
                          ),
                          itemCount: allBounties.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: Space.m),
                          itemBuilder: (context, i) {
                            final b = allBounties[i];
                            final prog = bountyProgress(b, stats);
                            final isClaimed = claimed.contains(b.id);
                            final isReady = isBountyReady(b, stats, claimed);
                            final frac = b.target <= 0
                                ? 1.0
                                : (prog / b.target).clamp(0.0, 1.0);
                            return Panel(
                              key: ValueKey('bounty-${b.id}'),
                              padding: const EdgeInsets.all(Space.m),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        isClaimed
                                            ? Icons.check_circle
                                            : isReady
                                            ? Icons.auto_awesome
                                            : Icons.flag_outlined,
                                        size: 20,
                                        color: isClaimed
                                            ? EmberColors.success
                                            : isReady
                                            ? EmberColors.gold
                                            : EmberColors.ember,
                                      ),
                                      const SizedBox(width: Space.s),
                                      Expanded(
                                        child: Text(
                                          b.title,
                                          style: EmberText.h2.copyWith(
                                            color: isReady
                                                ? EmberColors.gold
                                                : EmberColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: Space.s,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: EmberColors.ember.withValues(
                                            alpha: 0.16,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          border: Border.all(
                                            color: EmberColors.ember.withValues(
                                              alpha: 0.55,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          '+${b.rewardEmbers} Embers',
                                          style: EmberText.micro.copyWith(
                                            color: EmberColors.gold,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: Space.xs),
                                  Text(b.subtitle, style: EmberText.bodyDim),
                                  const SizedBox(height: Space.s),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: frac,
                                            minHeight: 8,
                                            backgroundColor:
                                                const Color(0xFF171021),
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  isClaimed
                                                      ? EmberColors.success
                                                      : isReady
                                                      ? EmberColors.gold
                                                      : EmberColors.ember,
                                                ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: Space.m),
                                      Text(
                                        '$prog / ${b.target}',
                                        style: EmberText.micro.copyWith(
                                          color: EmberColors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (isReady) ...[
                                    const SizedBox(height: Space.m),
                                    SizedBox(
                                      width: double.infinity,
                                      child: EmberButton(
                                        'Claim +${b.rewardEmbers} Embers',
                                        key: ValueKey('claim-${b.id}'),
                                        primary: true,
                                        dense: true,
                                        icon: Icons.local_fire_department,
                                        onTap: () {
                                          Haptics.medium();
                                          AudioService.instance?.playSfx(
                                            'ember_gain',
                                          );
                                          c.claimBounty(b.id);
                                        },
                                      ),
                                    ),
                                  ] else if (isClaimed) ...[
                                    const SizedBox(height: Space.xs),
                                    Text(
                                      'CLAIMED',
                                      style: EmberText.micro.copyWith(
                                        color: EmberColors.success,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
