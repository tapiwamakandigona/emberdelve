// lib/ui/screens/title_screen.dart — part of screens.dart (see library header there).
part of '../screens.dart';

class TitleScreen extends StatelessWidget {
  final GameController c;
  const TitleScreen(this.c, {super.key});
  @override
  Widget build(BuildContext context) {
    final m = c.meta;
    void openBell() =>
        Navigator.of(context).push(emberRoute((_) => BellScreen(c)));
    // v0.153.0 The Shared Fire: first contact with the shared delve is the
    // title's own Daily button — taught after a first FINISHED run (won or
    // lost; retention lane — the losing new player needs tomorrow's reason
    // most), never after a daily has been played. Idempotent across
    // rebuilds (_fire no-ops while a tip is active or once seen).
    c.tipDirector.onTitleArrival(
      playedBefore: m.runsPlayed >= 1,
      dailyPlayed: m.dailiesPlayed >= 1,
    );
    // Hearth colors (v0.3.3): the active theme retints the title hearth.
    // The default theme passes null tints => byte-identical classic render.
    final theme = hearthThemeDef(m.activeTheme);
    final themed = theme.id != defaultTheme;
    final warm = themed ? Color(theme.warmArgb) : null;
    final bright = themed ? Color(theme.brightArgb) : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        const Vignette(strength: 0.55),
        // The shaft stays visible around the hearth; the menu sits on dark.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x33141019), Color(0x59141019), Color(0xD9141019)],
              stops: [0, .32, .56],
            ),
          ),
        ),
        EmberDrift(count: 30, warm: warm, bright: bright),
        // Scroll-safe shell: on tall phones the Spacers breathe as before; on
        // short screens (<=320x568) the column scrolls instead of overflowing.
        //
        // PERF (2026-07-26, remaining-work §5): any setState below a
        // LayoutBuilder marks the LayoutBuilder needs-layout, and its relayout
        // marks needs-paint UP to the nearest ancestor boundary — which was the
        // ROUTE's boundary, so every 80ms button-press animation repainted the
        // entire screen (probe: title storm 38.8 paints/frame). The boundary
        // ABOVE the LayoutBuilder stops that bubble; the one BELOW it makes the
        // contained repaint a recomposite instead of a subtree repaint.
        RepaintBoundary(
          child: LayoutBuilder(
            builder: (context, box) {
              return RepaintBoundary(
                child: ScrollComfort(
                  child: SingleChildScrollView(
                    // Tablet clamp (v0.26.0): Center + maxWidth keep the menu
                    // column from stretching edge to edge on 800dp tablets.
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: box.maxHeight,
                          maxWidth: kMaxContentWidth,
                        ),
                        child: IntrinsicHeight(
                          child: Padding(
                            // Keep the full returning title in view even
                            // with a longer weekly rule. Trim outer whitespace,
                            // not text size or touch targets (0.186.0).
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.xl,
                              vertical: Space.m,
                            ),
                            child: Column(
                              children: [
                                Align(
                                  alignment: Alignment.topRight,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (box.maxWidth >= 336)
                                        Flexible(
                                          child: TextButton(
                                            key: const ValueKey('bell-story'),
                                            onPressed: openBell,
                                            style: TextButton.styleFrom(
                                              padding: EdgeInsets.zero,
                                              minimumSize: const Size(48, 48),
                                            ),
                                            child: Tooltip(
                                              message: 'The Borrowed Bell • Free story',
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Icons
                                                        .notifications_active_outlined,
                                                  ),
                                                  if (box.maxWidth >= 360)
                                                    const Text(' Bell'),
                                                ],
                                              ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      // The Ledger (v0.3.3): lifetime stats + hearth colors.
                                      // v0.180.0 The Open Book: the manual,
                                      // reachable before the first delve.
                                      // Same glyph as the fight's own "?".
                                      // Up here it costs the fold nothing.
                                      // v0.188.0: Quests (Hearth Bounties) & Tavern Sub-Games + Crucible Levels
                                      // in the top bar (zero extra vertical height, keeps 412x915 fold clean).
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          IconButton(
                                            key: const ValueKey('quests-button'),
                                            icon: const Icon(
                                              Icons.flag_rounded,
                                              color: EmberColors.gold,
                                              size: 25,
                                            ),
                                            tooltip: 'Quests',
                                            onPressed: () {
                                              AudioService.instance?.playSfx(
                                                'ui_tap',
                                              );
                                              Navigator.of(context).push(
                                                emberRoute(
                                                  (_) => BountiesScreen(c),
                                                ),
                                              );
                                            },
                                          ),
                                          if (claimableBounties(
                                            m.bountyStats,
                                            m.claimedBounties,
                                          ).isNotEmpty)
                                            Positioned(
                                              right: 8,
                                              top: 8,
                                              child: IgnorePointer(
                                                child: Container(
                                                  key: const ValueKey(
                                                    'quests-ready-dot',
                                                  ),
                                                  width: 9,
                                                  height: 9,
                                                  decoration: const BoxDecoration(
                                                    color: EmberColors.ember,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      IconButton(
                                        key: const ValueKey('tavern-button'),
                                        icon: const Icon(
                                          Icons.casino_outlined,
                                          color: EmberColors.ember,
                                          size: 25,
                                        ),
                                        tooltip: 'Tavern & Crucible',
                                        onPressed: () {
                                          AudioService.instance?.playSfx(
                                            'ui_tap',
                                          );
                                          Navigator.of(context).push(
                                            emberRoute(
                                              (_) => TavernHubScreen(c, initialTab: 2),
                                            ),
                                          );
                                        },
                                      ),
                                      IconButton(
                                        key: const ValueKey('how-to-play'),
                                        icon: const Icon(
                                          Icons.help_outline,
                                          color: EmberColors.textDim,
                                          size: 26,
                                        ),
                                        tooltip: tr(context, 'How to play'),
                                        onPressed: () {
                                          AudioService.instance?.playSfx(
                                            'ui_tap',
                                          );
                                          Navigator.of(context).push(
                                            emberRoute(
                                              (_) => const PrimerScreen(),
                                            ),
                                          );
                                        },
                                      ),
                                      IconButton(
                                        key: const ValueKey('ledger-button'),
                                        icon: const Icon(
                                          Icons.menu_book,
                                          color: EmberColors.textDim,
                                          size: 26,
                                        ),
                                        tooltip: tr(context, 'The Ledger'),
                                        onPressed: () {
                                          AudioService.instance?.playSfx(
                                            'ui_tap',
                                          );
                                          Navigator.of(context).push(
                                            emberRoute((_) => LedgerScreen(c)),
                                          );
                                        },
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.settings,
                                          color: EmberColors.textDim,
                                          size: 26,
                                        ),
                                        tooltip: tr(context, 'Settings'),
                                        onPressed: () {
                                          AudioService.instance?.playSfx(
                                            'ui_tap',
                                          );
                                          Navigator.of(context).push(
                                            emberRoute(
                                              (_) => SettingsScreen(controller: c),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(),
                                // Drawn logotype: glow bloom + charred-top/molten-bottom fill +
                                // spark pinpricks (visuals.md #1 — never a plain Text).
                                const EmberLogotype('EMBERDELVE', fontSize: 42),
                                const SizedBox(height: Space.xs),
                                const KeeperTitle(),
                                const SizedBox(height: Space.l),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    ResourcePip(
                                      Icons.local_fire_department,
                                      EmberColors.ember,
                                      m.embers,
                                      'EMBERS',
                                      imageAsset: Art.currencyEmber,
                                    ),
                                    const SizedBox(width: Space.xl),
                                    _statText(
                                      '${m.runsWon}/${m.runsPlayed}',
                                      tr(context, 'WINS'),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                // The Gathered Hearth (v0.42.0): every unlocked
                                // delver idles at the fire, so the roster you
                                // earned is visible the moment the game opens.
                                // One delver renders exactly as it always did.
                                _GatheredHearth(m, warm: warm, bright: bright),
                                // v0.62.0 The Kept Fire: one warm line for a
                                // player returning after a week or more away.
                                // Pure derived state (newest runHistory date) —
                                // it clears itself the moment a new run banks.
                                // No streaks, no guilt, no ask (§Ethics).
                                if (keptFireLine(m) != null) ...[
                                  const SizedBox(height: Space.m),
                                  Text(
                                    keptFireLine(m)!,
                                    key: const ValueKey('kept-fire-line'),
                                    style: EmberText.micro.copyWith(
                                      color: EmberColors.textDim,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                                // v0.71.0 The First Words: the premise, told
                                // once — only a profile with no ended run
                                // sees it (the review that asked "what's a
                                // delve" never could again). §Ethics: states
                                // the fiction, asks nothing.
                                if (firstWordsLine(m) != null) ...[
                                  const SizedBox(height: Space.m),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: Space.l,
                                    ),
                                    child: Text(
                                      tr(context, firstWordsLine(m)!),
                                      key: const ValueKey('first-words'),
                                      style: EmberText.micro.copyWith(
                                        color: EmberColors.textDim,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: Space.xl),
                                // Difficulty selector (v0.3.2): sticky, honest about the trade —
                                // easier fights pay fewer embers, harder fights pay more. The
                                // Daily Delve ignores it (shared seed, level field for everyone).
                                _DifficultySelector(c),
                                const SizedBox(height: Space.s),
                                // The Shorter Road (v0.49.0): sticky Short
                                // Delve format toggle — six floors instead of
                                // nine, composing with any difficulty. Plain
                                // words; shared delves (Daily/Weekly) ignore it.
                                _ShortRoadToggle(c),
                                const SizedBox(height: Space.m),
                                // Primary CTA in the thumb zone.
                                SizedBox(
                                  width: double.infinity,
                                  child: EmberButton(
                                    'Delve',
                                    primary: true,
                                    icon: Icons.bolt,
                                    onTap: () => c.startRun(
                                      character: defaultCharacter,
                                      boons: true,
                                      shortRoad: c.meta.preferShortRoad,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: Space.m),
                                _EternalEntry(c),
                                // Daily Delve: one shared seed per local calendar date — everyone
                                // gets the same delve. No streaks, no expiry pressure (§Ethics).
                                SizedBox(
                                  width: double.infinity,
                                  child: EmberButton(
                                    tr(
                                      context,
                                      'Daily Delve — {date}',
                                      args: {
                                        'date':
                                            Localizations.localeOf(
                                                  context,
                                                ).languageCode ==
                                                'en'
                                            ? _dailyLabel()
                                            : MaterialLocalizations.of(
                                                context,
                                              ).formatShortMonthDay(
                                                DateTime.now(),
                                              ),
                                      },
                                    ),
                                    icon: Icons.today,
                                    onTap: () => c.startDailyRun(
                                      character: defaultCharacter,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: Space.xs),
                                // Today's Trial (v0.9.0): the ONE declared rule
                                // this date carries, spelled out before you
                                // commit — same charter as the weekly modifier
                                // line. A goal day states its bonus as a fact.
                                Text(
                                  _dailyTrialLine(),
                                  key: const ValueKey('daily-trial-line'),
                                  style: EmberText.micro.copyWith(
                                    color: EmberColors.textDim,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                if (box.maxWidth < 336) ...[
                                  const SizedBox(height: Space.s),
                                  OutlinedButton.icon(
                                    icon: const Icon(
                                      Icons.notifications_active_outlined,
                                    ),
                                    label: const Text(
                                      'The Borrowed Bell  ·  Free story',
                                    ),
                                    onPressed: openBell,
                                  ),
                                ],
                                // Daily recap (v0.3.4): a small honest checkmark on the day it was
                                // played. Replaying stays allowed — no lockout, no streaks.
                                if (m.lastDailyDate ==
                                    dailyKey(DateTime.now())) ...[
                                  const SizedBox(height: Space.s),
                                  Text(
                                    dailyRecapLine(
                                      won: m.lastDailyWon,
                                      floor: m.lastDailyFloor,
                                      floors: m.lastDailyFloors,
                                    ),
                                    key: const ValueKey('daily-recap'),
                                    style: EmberText.micro,
                                    textAlign: TextAlign.center,
                                  ),
                                  // THE MORROW'S DELVE (retention lane):
                                  // with today's daily done, the recap also
                                  // states tomorrow's declared rule — a
                                  // concrete reason day 2 is a DIFFERENT
                                  // delve, told as a fact (§Ethics: no
                                  // countdowns, no streaks, no owing).
                                  const SizedBox(height: Space.xs),
                                  Text(
                                    morrowTrialLine(DateTime.now()),
                                    key: const ValueKey('morrow-trial'),
                                    style: EmberText.micro.copyWith(
                                      color: EmberColors.textDim,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  if (m.dailyBestFloor > 0) ...[
                                    const SizedBox(height: Space.xs),
                                    Text(
                                      m.dailyRunChain >= 2
                                          ? '${tr(context, 'Best daily: floor {floor} · {embers} embers', args: {'floor': m.dailyBestFloor, 'embers': m.dailyBestEmbers})} · ${tr(context, '{days} days in a row', args: {'days': m.dailyRunChain})}'
                                          : tr(
                                              context,
                                              'Best daily: floor {floor} · {embers} embers',
                                              args: {
                                                'floor': m.dailyBestFloor,
                                                'embers': m.dailyBestEmbers,
                                              },
                                            ),
                                      key: const ValueKey('daily-personal-best'),
                                      style: EmberText.micro.copyWith(
                                        color: EmberColors.gold,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ]
                                // Day-2 arrival (retention lane): a player
                                // whose LAST daily was yesterday's gets one
                                // honest line — today's delve is new. Same
                                // single record, no history, no chain talk.
                                else if (m.lastDailyDate ==
                                    dailyKey(
                                      DateTime.now().subtract(
                                        const Duration(days: 1),
                                      ),
                                    )) ...[
                                  const SizedBox(height: Space.s),
                                  Text(
                                    dailyReturnLine(
                                      won: m.lastDailyWon,
                                      floor: m.lastDailyFloor,
                                    ),
                                    key: const ValueKey('daily-return'),
                                    style: EmberText.micro,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                                // THE SEVEN HEARTHS (v0.178.0, retention
                                // lane): the first-week arc. One hearth per
                                // distinct day a delve ends — never
                                // consecutive-day pressure, nothing goes out
                                // (§Ethics; lib/game/hearths.dart). The row
                                // retires after the settlement day: the arc
                                // resolves instead of trailing off.
                                if (!m.sevenHearthsSettled ||
                                    m.lastHearthDay ==
                                        dailyKey(DateTime.now())) ...[
                                  const SizedBox(height: Space.s),
                                  Row(
                                    key: const ValueKey('hearth-row'),
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      for (var i = 0; i < hearthCount; i++)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 3,
                                          ),
                                          child: Icon(
                                            Icons.local_fire_department,
                                            size: 16,
                                            color: i < m.hearthDaysLit
                                                ? EmberColors.ember
                                                : EmberColors.textDim
                                                      .withValues(alpha: 0.35),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: Space.xs),
                                  Text(
                                    hearthLine(m.hearthDaysLit),
                                    key: const ValueKey('hearth-line'),
                                    style: EmberText.micro.copyWith(
                                      color: EmberColors.textDim,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                                const SizedBox(height: Space.s),
                                // Weekly Delve (P3): one shared seed AND one declared
                                // modifier per Monday-aligned week — the same challenge
                                // for everyone. No streaks, no expiry (§Ethics).
                                SizedBox(
                                  width: double.infinity,
                                  child: EmberButton(
                                    // v0.180.0 The Shorter Title: "Weekly"
                                    // alone — the rule name is the news, and
                                    // "Weekly Delve — Cold Quarter" wrapped to
                                    // two lines on 360-wide phones.
                                    tr(
                                      context,
                                      'Weekly — {rule}',
                                      args: {'rule': _weeklyModifierName()},
                                    ),
                                    key: const ValueKey('weekly-delve'),
                                    icon: Icons.event_repeat,
                                    onTap: () => c.startWeeklyRun(
                                      character: defaultCharacter,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: Space.xs),
                                // The rule, spelled out before you commit — the modifier
                                // IS the difficulty, so it must never be a surprise.
                                Text(
                                  _weeklyModifierBlurb(),
                                  key: const ValueKey('weekly-modifier'),
                                  style: EmberText.micro.copyWith(
                                    color: EmberColors.textDim,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                // Weekly recap: a small honest checkmark for the week it
                                // was played. Replaying stays allowed — no lockout.
                                if (m.lastWeeklyKey ==
                                    weeklyKey(_thisWeek())) ...[
                                  const SizedBox(height: Space.s),
                                  Text(
                                    weeklyRecapLine(
                                      won: m.lastWeeklyWon,
                                      floor: m.lastWeeklyFloor,
                                      floors: m.lastWeeklyFloors,
                                    ),
                                    key: const ValueKey('weekly-recap'),
                                    style: EmberText.micro,
                                    textAlign: TextAlign.center,
                                  ),
                                  // The Coming Rule (v0.109.0): next Monday's
                                  // modifier, a fact of the rotation shown only
                                  // once this week is played. An appointment,
                                  // not a nag — no countdown (§Ethics).
                                  const SizedBox(height: Space.xs),
                                  Text(
                                    comingRuleLine(_thisWeek()),
                                    key: const ValueKey('weekly-coming-rule'),
                                    style: EmberText.micro.copyWith(
                                      color: EmberColors.textDim,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  // v0.127.0 The Full Rotation: the collection
                                  // fact, shown only once it exists (the
                                  // waymark-line rule: no homework at zero).
                                  if (m.weeklyRulesWon
                                      .where(legalRuleLabels().contains)
                                      .isNotEmpty) ...[
                                    const SizedBox(height: Space.xs),
                                    Text(
                                      'Rules taken: '
                                      '${m.weeklyRulesWon.where(legalRuleLabels().contains).length}'
                                      ' of ${legalRuleLabels().length}',
                                      key: const ValueKey('weekly-rules-taken'),
                                      style: EmberText.micro.copyWith(
                                        color: EmberColors.textDim,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ],
                                const SizedBox(height: Space.s),
                                SizedBox(
                                  width: double.infinity,
                                  child: EmberButton(
                                    'Choose a delver',
                                    ghost: true,
                                    onTap: () => Navigator.of(context).push(
                                      emberRoute((_) => CharacterScreen(c)),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: Space.xs),
                                // v0.180.0 The Shorter Title: the three quiet
                                // links used to be three full-height text
                                // buttons (~150 logical px on a 360×800
                                // phone). Provings and the seed share one
                                // compact row; the waymark keeps its own line.
                                // Same keys, same destinations.
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    // The Provings (v0.38.0): curated, exact
                                    // delves. The count is a fact, not a nag.
                                    TextButton(
                                      key: const ValueKey('provings-button'),
                                      style: _quietLink,
                                      onPressed: () {
                                        AudioService.instance?.playSfx(
                                          'ui_confirm',
                                        );
                                        Navigator.of(context).push(
                                          emberRoute((_) => ProvingsScreen(c)),
                                        );
                                      },
                                      child: Text(
                                        'Provings — '
                                        '${m.provingsCleared.length} of '
                                        '${provings.length}',
                                        style: EmberText.micro.copyWith(
                                          color: EmberColors.textDim,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '·',
                                      style: EmberText.micro.copyWith(
                                        color: EmberColors.textDim,
                                      ),
                                    ),
                                    // Seeded delve (v0.3.4): a shared seed IS
                                    // a shared delve. Small, out of the flow.
                                    TextButton(
                                      key: const ValueKey('seeded-delve'),
                                      style: _quietLink,
                                      onPressed: () => _promptSeed(context),
                                      child: Text(
                                        tr(context, 'Delve a seed'),
                                        style: EmberText.micro.copyWith(
                                          color: EmberColors.textDim,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                // The Waymark Line (v0.121.0): the nearest
                                // unearned honor, named before the run — the
                                // summary's WITHIN REACH panel, promoted to
                                // where session intent forms. Hidden entirely
                                // until some real progress exists; tap opens
                                // the Ledger where the full list lives.
                                if (ach.waymarkLine(m) != null)
                                  TextButton(
                                    key: const ValueKey('waymark-line'),
                                    style: _quietLink,
                                    onPressed: () {
                                      AudioService.instance?.playSfx(
                                        'ui_confirm',
                                      );
                                      Navigator.of(context).push(
                                        emberRoute((_) => LedgerScreen(c)),
                                      );
                                    },
                                    child: Text(
                                      ach.waymarkLine(m)!,
                                      style: EmberText.micro.copyWith(
                                        color: EmberColors.textDim,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                // The Hearthside Post (v0.15.0): shown ONCE per
                                // release after an update, dismissed forever with
                                // one tap, re-readable from Settings. Fresh
                                // installs never see it (stamped at boot).
                                if (m.lastSeenNewsVersion !=
                                        currentAppVersion &&
                                    newsFor(currentAppVersion) != null) ...[
                                  const SizedBox(height: Space.m),
                                  _HearthsidePost(c),
                                ],
                                // The Watchtower (v0.21.0): the opt-in launch
                                // check found a newer release. ONE quiet line,
                                // never a modal or badge; tap opens Settings
                                // and the dismissal sticks per-version.
                                AnimatedBuilder(
                                  animation: UpdateService.instance.tick,
                                  builder: (context, _) {
                                    final tag =
                                        UpdateService.instance.noticeTag;
                                    if (tag == null) {
                                      return const SizedBox.shrink();
                                    }
                                    return TextButton(
                                      key: const ValueKey('update-notice'),
                                      onPressed: () {
                                        UpdateService.instance.dismissNotice();
                                        Navigator.of(context).push(
                                          emberRoute(
                                            (_) => SettingsScreen(controller: c),
                                          ),
                                        );
                                      },
                                      child: Text(
                                        'v$tag is available — see Settings',
                                        style: EmberText.micro.copyWith(
                                          color: EmberColors.textDim,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        // v0.153.0: the shared-delve card floats over the menu, pointing at
        // the Daily button it teaches. StatefulBuilder because TitleScreen
        // is stateless and dismissTip persists without notifying.
        if (c.tipDirector.active == ContextTips.sharedDelve)
          StatefulBuilder(
            builder: (context, setTip) => c.tipDirector.active == null
                ? const SizedBox.shrink()
                : _ContextTip(
                    id: c.tipDirector.active!,
                    onDismiss: () => setTip(c.dismissTip),
                  ),
          ),
      ],
    );
  }

  /// Custom-seed dialog: paste a number from a summary screen (exact replay)
  /// or type any word (hashed deterministically — same word, same delve).
  void _promptSeed(BuildContext context) {
    final input = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: EmberColors.surface,
        // Tighter inset than the 40px default (overflow sweep 2026-08-25):
        // at 320px @ 1.3x text the narrow dialog pushed the rumor preview
        // under the scroll fold, cutting the line in half visually.
        insetPadding: const EdgeInsets.symmetric(
          horizontal: Space.l,
          vertical: Space.xl,
        ),
        title: Text(tr(context, 'Delve a seed'), style: EmberText.h2),
        // Scrollable so the rumor preview (v0.53.0) never overflows the
        // dialog on tight screens (320px @ 1.3x text scale — plate-proven).
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr(
                  context,
                  'A seed decides the whole delve — map, offers, rolls. '
                  'Paste a Delve Code or a number from a run summary, or '
                  'type any word.',
                ),
                style: EmberText.bodyDim,
              ),
              const SizedBox(height: Space.m),
              TextField(
                key: const ValueKey('seed-field'),
                controller: input,
                autofocus: true,
                style: EmberText.body,
                decoration: InputDecoration(
                  hintText: tr(context, 'code, seed, or word'),
                ),
              ),
              // The Rumor (v0.53.0): live, honest preview — the seed already
              // chose the boss (pure bossForSeed read, lib/game/rumor.dart),
              // so a shared code can say what waits at the bottom before the
              // first die is rolled.
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: input,
                builder: (_, v, _) {
                  final seed =
                      decodeDelveCode(v.text)?.seed ?? parseSeedInput(v.text);
                  if (seed == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: Space.m),
                    child: Text(
                      rumorForSeed(seed),
                      key: const ValueKey('rumor-preview'),
                      style: EmberText.bodyDim,
                      textAlign: TextAlign.center,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(tr(context, 'Cancel'), style: EmberText.bodyDim),
          ),
          TextButton(
            key: const ValueKey('seed-start'),
            onPressed: () {
              // v0.37.0: a Delve Code carries the WHOLE challenge — seed,
              // delver, difficulty, ascension. Locked tiers still clamp
              // down via startRun's clampRunParams guarantee.
              final code = decodeDelveCode(input.text);
              if (code != null) {
                Navigator.of(dialogCtx).pop();
                c.startRun(
                  character: code.character,
                  boons: true,
                  seed: code.seed,
                  difficulty: code.difficulty,
                  ascension: code.ascension,
                  // v0.49.0: the code carries the format too, so a short
                  // run's code reproduces the same six-layer map.
                  shortRoad: code.shortRoad,
                );
                return;
              }
              final seed = parseSeedInput(input.text);
              if (seed == null) return; // blank: nothing to delve
              Navigator.of(dialogCtx).pop();
              c.startRun(
                character: defaultCharacter,
                boons: true,
                seed: seed,
                // A bare seed respects the visible title-screen toggle; a
                // full Delve Code (above) overrides it with its own bit.
                shortRoad: c.meta.preferShortRoad,
              );
            },
            child: Text(
              tr(context, 'Delve'),
              style: EmberText.body.copyWith(color: EmberColors.ember),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statText(String v, String l) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(v, style: EmberText.value.copyWith(fontSize: 18)),
      Text(l, style: EmberText.micro),
    ],
  );

  /// Local calendar date the daily seed is drawn from, e.g. "Jul 24".
  static String _dailyLabel() {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final now = DateTime.now();
    return '${months[now.month - 1]} ${now.day}';
  }

  /// The current Monday-aligned week index (local clock). One place so the
  /// button, blurb, and recap can never disagree about which week it is.
  static int _thisWeek() => weekIndexForDate(DateTime.now());

  /// Display name of this week's declared modifier, e.g. "Flint Week".
  static String _weeklyModifierName() => weeklyRuleFor(_thisWeek()).name;

  /// One-line description of this week's modifier, shown under the button.
  static String _weeklyModifierBlurb() => weeklyRuleFor(_thisWeek()).blurb;

  /// v0.180.0 The Shorter Title: quiet footer links keep a 40-px touch
  /// target but drop Material's 48-px minimum and wide padding.
  static final ButtonStyle _quietLink = TextButton.styleFrom(
    minimumSize: const Size(0, 40),
    padding: const EdgeInsets.symmetric(horizontal: Space.xs),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  /// Today's Trial line under the Daily Delve button (v0.9.0): the trial
  /// name, its rule, and — on a goal day — the ember bonus, stated as a
  /// fact. No countdowns, no pressure (§Ethics).
  static String _dailyTrialLine() {
    final now = DateTime.now();
    final t = trialForDate(now.year, now.month, now.day);
    final bonus = t.emberBonus > 0
        ? ' Met, it pays +${t.emberBonus} embers.'
        : '';
    return '${t.name} — ${t.blurb}$bonus';
  }
}

/// The Gathered Hearth (v0.42.0): the title fire with every unlocked delver
/// idling around it — collection progress as a scene, not a counter. Unlock
/// order decides the seating: the kindler keeps their old spot left of the
/// fire, and each newly unlocked delver alternates right, left, right...
/// facing the flames. With only the kindler unlocked this renders the exact
/// pre-v0.42.0 row. FittedBox scales the whole gathering down on narrow
/// screens so a full company can never overflow 320px (overflow probe).
class _GatheredHearth extends StatelessWidget {
  final MetaState m;
  final Color? warm;
  final Color? bright;
  const _GatheredHearth(this.m, {this.warm, this.bright});

  @override
  Widget build(BuildContext context) {
    final unlocked = [
      for (final id in [...charactersOrder, ...deepCharactersOrder])
        if (m.isUnlocked(id)) id,
    ];
    // Alternate seats around the fire in unlock-price order: even index
    // sits left (default facing, toward the fire), odd sits right (flipped
    // toward the fire). Left list is built outer-to-inner so the kindler
    // always ends up beside the flames.
    final left = <String>[];
    final right = <String>[];
    for (final (i, id) in unlocked.indexed) {
      if (i.isEven) {
        left.insert(0, id);
      } else {
        right.add(id);
      }
    }
    // A fuller hearth seats slightly smaller delvers so five sprites plus
    // the fire still read as one campfire scene, not a police lineup.
    final h = unlocked.length <= 2
        ? 72.0
        : unlocked.length == 3
        ? 64.0
        : 58.0;
    // v0.67.0: each hearth delver wears their own dye — the title fire is
    // where per-delver coats become visible at a glance.
    ColorFilter? dyeFor(String id) => Art.dyeFilter(m.dyeFor(id));
    final glowColor = warm ?? EmberColors.ember;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.l),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: RadialGradient(
          center: const Alignment(0, 0.35),
          radius: 0.85,
          colors: [
            glowColor.withValues(alpha: 0.22),
            glowColor.withValues(alpha: 0.0),
          ],
        ),
      ),
      child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        key: const ValueKey('gathered-hearth'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final id in left) ...[
            SpriteView(
              id,
              key: ValueKey('hearth-$id'),
              height: h,
              dye: dyeFor(id),
            ),
            SizedBox(width: id == left.last ? Space.l : Space.s),
          ],
          CampFire(size: 40, warm: warm, bright: bright),
          for (final id in right) ...[
            SizedBox(width: id == right.first ? Space.l : Space.s),
            SpriteView(
              id,
              key: ValueKey('hearth-$id'),
              height: h,
              flipX: true,
              dye: dyeFor(id),
            ),
          ],
        ],
      ),
    ),
    );
  }
}

/// The Shorter Road (v0.49.0): sticky Short Delve toggle under the
/// difficulty selector. Six floors instead of nine — the whole delve grammar
/// (elite, rest, shop, boss) in roughly half a sit. States the format and
/// stops: no bonus, no penalty, no pressure (spec §Ethics). The Daily and
/// Weekly ignore it — shared delves stay identical for everyone.
class _ShortRoadToggle extends StatelessWidget {
  final GameController c;
  const _ShortRoadToggle(this.c);

  @override
  Widget build(BuildContext context) {
    final on = c.meta.preferShortRoad;
    return GestureDetector(
      key: const ValueKey('short-road-toggle'),
      onTap: () {
        AudioService.instance?.playSfx('ui_tap');
        c.setPreferShortRoad(!on);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(
          horizontal: Space.m,
          vertical: Space.s,
        ),
        decoration: BoxDecoration(
          color: EmberColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: on ? EmberColors.ember : EmberColors.line),
        ),
        child: Row(
          children: [
            Icon(
              on ? Icons.check_box : Icons.check_box_outline_blank,
              size: 15,
              color: on ? EmberColors.ember : EmberColors.textDim,
            ),
            const SizedBox(width: Space.s),
            Flexible(
              child: Text(tr(context, 'SHORT DELVE'), style: EmberText.label),
            ),
            const SizedBox(width: Space.s),
            // Wrap freely, never ellipsize, never cap lines (title-scale
            // doctrine): the old ellipsis clipped mid-word on 320px
            // ("a sh…"), and a maxLines cap clipped the last word at 1.3x
            // text ("…a shorter" without its "sit"). The row grows; every
            // word survives every width and font scale.
            Expanded(
              child: Text(
                tr(context, 'six floors — a shorter sit'),
                style: EmberText.micro.copyWith(color: EmberColors.textDim),
                textAlign: TextAlign.right,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three-segment easy/normal/hard switch (v0.3.2). Sticky via MetaState and
/// honest about the trade (easier foes pay fewer embers, harder pay more) so
/// the choice is informed, never a trap. Daily Delve always runs on normal.
class _DifficultySelector extends StatelessWidget {
  final GameController c;
  const _DifficultySelector(this.c);

  static const _options = [
    ('easy', 'EASY', 'gentler foes · embers ×0.75'),
    ('normal', 'NORMAL', 'the delve as intended'),
    ('hard', 'HARD', 'brutal foes · embers ×1.25'),
  ];

  @override
  Widget build(BuildContext context) {
    final current = c.meta.preferredDifficulty;
    // First-run on-ramp (v0.3.3, analysis caveat 1): a brand-new profile is
    // steered to easy on the VISIBLE selector with an honest caption — 58%
    // of bot deaths on normal happen before a single fight is won, so new
    // players get an on-ramp, never a silent switch. One tap ends it.
    final hint = c.meta.steerToEasy && current == 'easy'
        ? ('easy', 'EASY', 'recommended for your first delve')
        : _options.firstWhere(
            (o) => o.$1 == current,
            orElse: () => _options[1],
          );
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: EmberColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: EmberColors.line),
          ),
          padding: const EdgeInsets.all(3),
          child: Row(
            children: [
              for (final (id, label, _) in _options)
                Expanded(
                  child: GestureDetector(
                    key: ValueKey('difficulty-$id'),
                    onTap: () {
                      // Ember Forge (v0.4.0): HARD is part of the Forge. A
                      // tap on the locked segment opens the sheet instead of
                      // silently failing — the lock icon says why.
                      if (!canSelectDifficulty(c.meta, id)) {
                        showForgeSheet(
                          context,
                          c,
                          source: ForgeSource.titleHard,
                        );
                        return;
                      }
                      AudioService.instance?.playSfx('ui_tap');
                      c.setPreferredDifficulty(id);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(vertical: Space.s),
                      decoration: BoxDecoration(
                        color: id == current
                            ? EmberColors.raised
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: id == current
                              ? EmberColors.ember
                              : Colors.transparent,
                        ),
                      ),
                      // FittedBox: the lock+label pair must never overflow
                      // the segment on 320px screens at 1.3x text (overflow
                      // probe) — scale down instead.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!canSelectDifficulty(c.meta, id)) ...[
                              const Icon(
                                Icons.lock,
                                size: 11,
                                color: EmberColors.textDim,
                              ),
                              const SizedBox(width: 3),
                            ],
                            Text(
                              tr(context, label),
                              textAlign: TextAlign.center,
                              style: EmberText.micro.copyWith(
                                color: id == current
                                    ? EmberColors.textPrimary
                                    : EmberColors.textDim,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.xs),
        Text(
          tr(context, hint.$3),
          style: EmberText.micro.copyWith(color: EmberColors.textDim),
        ),
        // v0.180.0 The Named Lock (R5 stage D, directive 2026-09-02d item 3):
        // the HARD segment carried a lock and nothing else — the only way to
        // learn what it held was to tap it. One dim line names it. Copy, not
        // a popup; gone the moment the Forge is open. No price here — the
        // sheet quotes the store's live figure.
        // The Open Door (2026-12): the line that names the Forge now opens
        // it. Read-then-tap used to land on dead text — the only door was
        // the small HARD segment above it. Still no popup, no price, no
        // timer: the player taps, or nothing happens. The chevron says it is
        // a door; the tap area stays inside the line's own height.
        if (!canSelectDifficulty(c.meta, 'hard'))
          Semantics(
            button: true,
            child: GestureDetector(
              key: const ValueKey('forge-hint'),
              behavior: HitTestBehavior.opaque,
              onTap: () =>
                  showForgeSheet(context, c, source: ForgeSource.titleHint),
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2, right: 3),
                      child: Icon(
                        Icons.lock,
                        size: 10,
                        color: EmberColors.textDim,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        tr(context, 'The Ember Forge opens HARD and Ascension.'),
                        textAlign: TextAlign.center,
                        style: EmberText.micro.copyWith(
                          color: EmberColors.textDim,
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 1, left: 1),
                      child: Icon(
                        Icons.chevron_right,
                        size: 13,
                        color: EmberColors.ember,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Boon pick — 1-of-3 starting blessing, always skippable (spec §Ethics: no
// timer, no decay; the offer is exactly what the sim telegraphed).
// ---------------------------------------------------------------------------

/// The Hearthside Post (v0.15.0): a small thank-you note after an update —
/// the release's name and 2–4 lines, with a single "Noted" button. Never a
/// badge, never a nag, never a link to spend money (§Ethics). Content lives
/// in data/news.dart; dismissal persists via GameController.dismissNews.
class _HearthsidePost extends StatelessWidget {
  final GameController c;
  const _HearthsidePost(this.c);
  @override
  Widget build(BuildContext context) {
    final entry = newsFor(currentAppVersion);
    if (entry == null) return const SizedBox.shrink();
    return Panel(
      key: const ValueKey('news-panel'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'THE HEARTHSIDE POST — v${entry.version}',
            style: EmberText.micro,
          ),
          const SizedBox(height: Space.xs),
          // This release's note is named after the panel itself — skip the
          // duplicate line rather than print the same words twice.
          if (entry.title.toLowerCase() != 'the hearthside post') ...[
            Text(entry.title, style: EmberText.body),
            const SizedBox(height: Space.s),
          ],
          for (final line in entry.lines)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.xs),
              child: Text(line, style: EmberText.bodyDim),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const ValueKey('news-dismiss'),
              onPressed: c.dismissNews,
              child: Text(
                tr(context, 'Noted'),
                style: EmberText.body.copyWith(color: EmberColors.ember),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// v0.62.0 The Kept Fire: the returning-player line, or null when it has
/// nothing honest to say. Shows only when the NEWEST remembered run is
/// [keptFireDays] or more calendar days old — a fresh profile, an active
/// player, or a malformed record all stay silent. Derived entirely from
/// runHistory: banking any run makes the newest date today and the line
/// retires itself. [now] is injectable for tests; production uses the
/// wall clock.
const int keptFireDays = 7;

/// v0.71.0 The First Words: a fresh profile's title tells the PREMISE —
/// a player review finished easy mode "still not understanding what's a
/// delve" (the tour teaches HOW, nothing said WHAT). Shown only while no
/// run has ever ended; the first banked run retires it forever. Pure
/// derived state, no save field — same self-clearing pattern as
/// [keptFireLine], and the two can never collide (kept-fire needs a
/// remembered run).
String? firstWordsLine(MetaState m) {
  if (m.runHistory.isNotEmpty || m.runsPlayed > 0) return null;
  return 'The delve is the dark below the hearth — floor under floor '
      'of it. Go down with your dice, come back with the Ember.';
}

String? keptFireLine(MetaState m, {DateTime? now}) {
  if (m.runHistory.isEmpty) return null;
  final dateStr = m.runHistory.first['date'] as String?;
  if (dateStr == null) return null;
  final last = DateTime.tryParse(dateStr);
  if (last == null) return null;
  final today = now ?? DateTime.now();
  final days = DateTime(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime(last.year, last.month, last.day)).inDays;
  if (days < keptFireDays) return null;
  return '$days days since your last delve — the hearth kept its fire.';
}
