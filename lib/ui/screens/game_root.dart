// lib/ui/screens/game_root.dart — part of screens.dart (see library header there).
part of '../screens.dart';

class GameRoot extends StatefulWidget {
  final GameController c;
  const GameRoot(this.c, {super.key});

  @override
  State<GameRoot> createState() => _GameRootState();
}

class _GameRootState extends State<GameRoot> {
  GameController get c => widget.c;

  @override
  void initState() {
    super.initState();
    // v0.177.0 The Banked Coals: decode all sprite sheets right after the
    // first frame — the title paints instantly, and every later sprite
    // (picker, map, first combat) renders on its first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      KeeperService.instance?.load();
      warmSpriteSheets(foes: false);
    });
  }

  // TalkBack (v0.19.0): speak phase changes ("Map", "Combat: Ash Thrall")
  // so a screen-reader player always knows where the delve took them.
  // Announced at most once per phase transition; silent for sighted play.
  String? _spokenPhase;

  void _speakPhase(BuildContext context, String? phase) {
    if (phase == _spokenPhase) return;
    _spokenPhase = phase;
    final enemy = c.state?['enemy'] as Map?;
    final spoken = switch (phase) {
      'boon' => 'Choose a boon',
      'map' => 'The delve map',
      'player_turn' =>
        'Combat: ${(enemy?['name'] as String?) ?? 'an enemy'} '
            'with ${enemy?['hp'] ?? '?'} HP',
      'keystone' => 'Choose a keystone',
      'reward' => 'Choose a reward',
      'rest' => 'A rest site',
      'shop' => 'A shop',
      'event' => 'An event',
      'run_won' => 'Victory. The run is won',
      'run_lost' => 'The run is lost',
      _ => null,
    };
    if (spoken != null) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        spoken,
        TextDirection.ltr,
      );
    }
  }

  // Screens that scope their own rebuilds (combat) keep ONE widget instance
  // across controller notifications. Handing the framework the identical child
  // widget makes Element.updateChild short-circuit, so a sim command no longer
  // re-runs that screen's build() top to bottom — the screen's own per-field
  // listeners rebuild only the sections whose data moved.
  //
  // Every other screen is still wrapped in AnimatedBuilder(animation: c), i.e.
  // exactly the old whole-screen rebuild. Opt in per screen, after measuring.
  Widget? _scopedScreen;
  String? _scopedKey;
  final GlobalKey<FlashToastHostState> _flashHost = GlobalKey();

  Widget _scoped(String key, Widget Function() create) {
    if (_scopedKey != key || _scopedScreen == null) {
      _scopedKey = key;
      _scopedScreen = create();
    }
    return _scopedScreen!;
  }

  Widget _whole(Widget Function() create) =>
      AnimatedBuilder(animation: c, builder: (context, _) => create());

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        // surface flash toasts after the frame
        final f = c.flash;
        final over = c.phase == 'run_won' || c.phase == 'run_lost';
        if (f != null && over && f.endsWith('first hearing')) {
          // The summary lists new songs itself; its title stays clear.
          c.flash = null;
        } else if (f != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            // C2-01: the toast lives in a top-anchored, tap-through host,
            // clear of the bottom-zone primary button.
            final host = _flashHost.currentState;
            if (host != null) {
              host.show(f);
            } else if (context.mounted) {
              showFlash(context, f);
            }
            c.flash = null;
          });
        }
        final phase = c.phase;
        _speakPhase(context, phase);
        Widget screen;
        switch (phase) {
          case 'boon':
            screen = _whole(() => BoonScreen(c));
            break;
          case 'map':
            screen = _whole(() => MapScreen(c));
            break;
          case 'player_turn':
            // Scoped screen: rebuilt by its own per-field listeners, not by
            // this builder (see [_scoped]).
            screen = _scoped('player_turn', () => CombatScreen(c));
            break;
          case 'keystone':
            screen = _whole(() => KeystoneScreen(c));
            break;
          case 'reward':
            screen = _whole(() => RewardScreen(c));
            break;
          case 'rest':
            screen = _whole(() => RestScreen(c));
            break;
          case 'shop':
            screen = _whole(() => ShopScreen(c));
            break;
          case 'event':
            screen = _whole(() => EventScreen(c));
            break;
          case 'run_won':
          case 'run_lost':
            screen = _whole(() => SummaryScreen(c));
            break;
          default:
            screen = _whole(() => TitleScreen(c));
        }
        if (phase != 'player_turn' && _scopedKey != null) {
          // Leaving a scoped screen drops the cached instance so the next
          // encounter starts from a fresh State.
          _scopedKey = null;
          _scopedScreen = null;
        }
        final enemy = c.state?['enemy'] as Map?;
        final bossFight =
            enemy != null && (enemy['boss'] == true || enemy['elite'] == true);
        // Flame-wipe smash-cut into combat; fade-through-black elsewhere
        // (visuals.md #12 — the stock cross-fade dies here).
        return PopScope(
          canPop: phase == null || phase == 'idle',
          onPopInvokedWithResult: (gone, _) {
            if (!gone) _back(context, over);
          },
          child: Scaffold(
          // PERF (v0.180.0 The Quiet Shell): the floating toast (showFlash —
          // heals, forges, rerolls, first hearings, invalid-move reasons)
          // animates inside the Scaffold's own layout, and every one of its
          // frames relaid the Scaffold and re-rasterized the whole body with
          // it (summary_probe: ~300 paints on each toast frame; the same
          // held for every combat toast). Boxed, a toast frame is the toast.
          body: FlashToastHost(
            key: _flashHost,
            overResources: phase == 'boon' || phase == 'player_turn' || phase == 'reward',
            child: RepaintBoundary(
              child: PhaseSwitcher(
                phaseKey: phase ?? 'title',
                flameWipe: phase == 'player_turn',
                child: ScreenBackground(
                  asset: Art.backgroundForPhase(
                    phase,
                    bossFight: bossFight,
                    deep: c.inDeep,
                  ),
                  // v0.28.0 The Shifting Strata: the rock changes as you
                  // descend (depth 0 = identity, so the title never grades).
                  // v0.35.0 The Vistas: player-selected grade composed with
                  // the strata depth grade in a single matrix.
                  // v0.115.0: the delve wears the RUN DELVER's vista.
                  grade: Art.backgroundGrade(
                    c.inDeep ? 0 : c.mapDepth,
                    c.inDeep ? defaultVista : c.activeRunVista,
                  ),
                  scrim: phase == null ? .3 : .45,
                  wash: Art.backgroundWash(
                    c.inDeep ? 0 : c.mapDepth,
                    c.inDeep ? defaultVista : c.activeRunVista,
                  ),
                  child: SafeArea(
                    child: KeyedSubtree(
                      key: ValueKey(phase ?? 'title'),
                      child: screen,
                    ),
                  ),
                ),
              ),
            ),
          ),
          ),
        );
      },
    );
  }

  /// Android Back inside a delve asks once instead of dropping the player on
  /// the home screen. On a finished run it is simply the way to the title.
  Future<void> _back(BuildContext context, bool over) async {
    if (over) return c.endToTitle();
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: EmberColors.surface,
        title: Text(tr(ctx, 'Leave the delve?'), style: EmberText.h2),
        content: Text(
          tr(ctx, 'It is saved. Open the game again and you stand right here.'),
          style: EmberText.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr(ctx, 'Close game')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr(ctx, 'Keep delving')),
          ),
        ],
      ),
    );
    if (leave == true) await SystemNavigator.pop();
  }
}

// ---------------------------------------------------------------------------
// Title
// ---------------------------------------------------------------------------
