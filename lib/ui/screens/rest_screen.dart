// lib/ui/screens/rest_screen.dart — part of screens.dart (see library header there).
part of '../screens.dart';

class RestScreen extends StatefulWidget {
  final GameController c;
  const RestScreen(this.c, {super.key});
  @override
  State<RestScreen> createState() => _RestScreenState();
}

class _RestScreenState extends State<RestScreen> {
  GameController get c => widget.c;

  @override
  void initState() {
    super.initState();
    // v0.139.0 The Shown Anvil: first contact with a live anvil defines
    // the temper system (map_screen's onMapArrival idiom). canTemper is
    // re-derived here so a spent anvil never teaches an absent button.
    final run = c.state?['run'] as Map?;
    // v0.160.0 The Second Strike: a tier-1 mark in the pool makes this
    // fire deepening's first-contact moment (custom dice are always in
    // the pool by construction; absent tier key = tier 1, v0.155.0).
    var shallow = false;
    final customs = run?['custom_dice'] as Map?;
    if (customs != null) {
      for (final v in customs.values) {
        if (((v as Map)['tier'] as int? ?? 1) == 1) shallow = true;
      }
    }
    c.tipDirector.onRestArrival(
      canTemper: (run?['tempers_used'] as int? ?? 0) < 2,
      hasShallowMark: shallow,
    );
  }

  bool _resting = false;

  /// The dice on the anvil while the hammer falls; null the rest of the time.
  ({Widget before, Widget after, VoidCallback done})? _anvil;

  void _strike(Widget before, Widget after, VoidCallback done) {
    if (_anvil != null || _resting) return;
    if (Motion.instance.reduced) {
      AudioService.instance?.playSfx('forge');
      return done();
    }
    setState(() => _anvil = (before: before, after: after, done: done));
  }

  void _forge(Map? run, String id, int index, String into) => _strike(
    DieChip(id, run: run, skin: c.activeRunSkin),
    DieChip(into, skin: c.activeRunSkin, selected: true),
    () => c.apply({'type': 'forge', 'die': index, 'into': into}),
  );

  Future<void> _temper() async {
    final pick = await showTemperSheet(context, c);
    if (pick == null || !mounted) return;
    final run = c.state!['run'] as Map?;
    final id =
        ((c.state!['player'] as Map)['dice'] as List)[pick.die - 1] as String;
    _strike(
      DieChip(id, run: run, skin: c.activeRunSkin),
      DieChip(
        id,
        run: run,
        skin: c.activeRunSkin,
        value: pick.face,
        selected: true,
      ),
      () => c.apply({
        'type': 'temper_face',
        'die': pick.die,
        'face': pick.face,
        'rune': pick.rune,
      }),
    );
  }

  /// Resting is a moment: the fire takes, the room warms, then the wound is
  /// closed. Half a second, skipped under Reduce Motion.
  Future<void> _sit(GameController c, {required bool heal}) async {
    if (heal && !Motion.instance.reduced) {
      setState(() => _resting = true);
      AudioService.instance?.playSfx('ember_gain', volume: .6);
      await Future<void>.delayed(const Duration(milliseconds: 520));
      if (!mounted) return;
    }
    c.apply({'type': 'rest'});
  }

  @override
  Widget build(BuildContext context) {
    final player = c.state!['player'] as Map;
    final run = c.state!['run'] as Map?;
    final dice0 = (player['dice'] as List).cast<String>();
    final forgeable = <int>[];
    for (var i = 0; i < dice0.length; i++) {
      if (resolveRunDie(run, dice0[i]).def.forgeTo.isNotEmpty) forgeable.add(i);
    }
    // v0.3.1 F9: never offer a heal that heals nothing.
    final fullHp = (player['hp'] as int) >= (player['max_hp'] as int);
    // v0.89.0: the button prints the exact outcome — sim's own arithmetic
    // (base + rest_bonus relics, capped at max), so it can never lie.
    final hp = player['hp'] as int;
    final heal = c.sim == null ? 0 : restHealPreview(c.sim!);
    // v0.132.0 The Second Mark: two tempers per delve. Once both are spent
    // the option disappears rather than sitting there greyed out (v7 rule).
    final tempersUsed = run?['tempers_used'] as int? ?? 0;
    final canTemper = tempersUsed < 2;
    // THE ROOMY HOLLOW (2026-09-01, Large Print sweep): at 320x568 with 1.3x
    // text the hollow's fixed prose + buttons exceed the column and the
    // Spacers cannot save it (78px overflow, caught by the mid-run plates).
    // Under pressure — big text on a short screen — the whole column becomes
    // one comfortable scroll; at normal scale nothing changes and nothing
    // scrolls (the no-scroll charter holds where it can).
    final mq = MediaQuery.of(context);
    final cramped =
        mq.textScaler.scale(100) > 115 && mq.size.height < 640 * 1.0;
    return Stack(
      fit: StackFit.expand,
      children: [
        _RoomBackdrop(c.inDeep ? 'deep' : 'rest'),
        const EmberDrift(count: 16, opacity: 0.6),
        if (_resting)
          Positioned.fill(
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                key: const ValueKey('rest-flare'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 520),
                curve: Curves.easeOut,
                builder: (_, v, _) => DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(.4, -.55),
                      radius: .5 + v,
                      colors: [
                        const Color(0xFFFFB257).withValues(
                          alpha: .55 * math.sin(v * math.pi * .85),
                        ),
                        const Color(0x00FF7A1E),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        Column(
          children: [
            _TopBar(c),
            // Tablet clamp (v0.26.0): content column caps at kMaxContentWidth.
            Expanded(
              child: ContentClamp(
                child: _hollowBody(
                  context,
                  c,
                  run,
                  forgeable,
                  dice0,
                  cramped,
                  canTemper: canTemper,
                  fullHp: fullHp,
                  hp: hp,
                  heal: heal,
                  tempersUsed: tempersUsed,
                ),
              ),
            ),
          ],
        ),
        if (_anvil case final a?)
          Positioned.fill(
            child: AnvilMoment(
              before: a.before,
              after: a.after,
              onDone: () {
                a.done();
                // Refused (it never should be): give the room back.
                if (mounted && c.phase == 'rest') setState(() => _anvil = null);
              },
            ),
          ),
        if (c.tipDirector.active != null)
          _ContextTip(
            id: c.tipDirector.active!,
            onDismiss: () => setState(c.dismissTip),
          ),
      ],
    );
  }

  /// THE ROOMY HOLLOW: the hollow's content in two arrangements. Normal
  /// scale keeps the designed still room — prose up top, Spacers breathing,
  /// buttons seated, forge list flexing. Under large-text pressure the same
  /// pieces stack in one ScrollComfort list so every word and button stays
  /// reachable; nothing is ellipsized, nothing overflows.
  Widget _hollowBody(
    BuildContext context,
    GameController c,
    Map? run,
    List<int> forgeable,
    List<String> dice0,
    bool cramped, {
    required bool canTemper,
    required bool fullHp,
    required int hp,
    required int heal,
    required int tempersUsed,
  }) {
    final prose = <Widget>[
      const SizedBox(height: Space.xl),
      // Centered explicitly: in the forge-list branch below the ListView
      // stretches its children, and an un-aligned title sat flush against
      // the left screen edge with its first glyph shaved (scroll audit
      // plate, 360×800, v0.180.0 The Centered Hollow).
      const Text(
        'A warm hollow',
        style: EmberText.h1,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: Space.xs),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.l),
        child: Text(
          canTemper
              ? 'Rest to heal, forge a die into something stronger, or '
                    'temper one face. '
                    '${tempersUsed == 0 ? 'Two marks a delve.' : 'One mark left.'}'
              : 'Rest to heal, or forge a die into something stronger. '
                    'One only.',
          style: EmberText.bodyDim,
          textAlign: TextAlign.center,
        ),
      ),
      const SizedBox(height: Space.xl),
      // v0.96.0 The Hearth Tale: one short tale of the world per
      // hollow, in a fixed lifetime sequence (lib/data/tales.dart)
      // — the "what's a delve" answer as a drip, not a card.
      // THE KINDLED TALE: the tale smolders in top-to-bottom (fx.dart
      // SmolderIn) — a paint-only reveal, so the full text is laid out,
      // semantic, and findable from frame one.
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
        child: SmolderIn(
          child: Text(
            '\u201C${hearthTale(c.meta.hearthTalesHeard)}\u201D',
            key: const ValueKey('hearth-tale'),
            style: EmberText.bodyDim.copyWith(
              fontStyle: FontStyle.italic,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ];
    final restButton = Padding(
      padding: const EdgeInsets.all(Space.l),
      child: SizedBox(
        width: double.infinity,
        child: EmberButton(
          // At full HP this is the ONLY exit when nothing is forgeable —
          // a disabled button here soft-locked the run (found in play
          // session 2026-07-24). The sim's `rest` command is safe at full
          // HP: it heals 0 and moves to the map.
          fullHp
              ? 'Move on — fully rested'
              : 'Rest — heal $heal HP '
                    '($hp\u00A0to\u00A0${hp + heal})',
          primary: !fullHp,
          icon: fullHp ? Icons.arrow_forward : Icons.local_fire_department,
          onTap: _resting ? null : () => _sit(c, heal: !fullHp),
        ),
      ),
    );
    final temperButton = canTemper
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.l),
            child: SizedBox(
              width: double.infinity,
              // v0.180.0 The Single Word: the count ('Two marks a delve.'
              // / 'One mark left.') is stated once, in the line above; the
              // button only acts, and so stays one line on every phone
              // (the old '— two per delve' suffix wrapped at 360 and 320).
              child: EmberButton(
                'Temper a face',
                key: const ValueKey('rest-temper'),
                icon: Icons.auto_awesome,
                onTap: _temper,
              ),
            ),
          )
        : null;
    final forgeChildren = <Widget>[
      const Text('FORGE', style: EmberText.micro),
      const SizedBox(height: Space.s),
      for (final i in forgeable)
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s),
          child: _forgeRow(run, dice0[i], i + 1),
        ),
    ];
    // THE OPEN FORGE (2026-09-01): the old default layout gave the forge
    // list only the leftover strip under the buttons — a ~107px letterbox
    // hiding most of a multi-row forge behind a nested scroll nobody could
    // see (scroll audit: 586px of hidden extent behind one visible row).
    // Whenever there IS something to forge, the whole hollow becomes one
    // full-height list: every option sits inline and short contents fit
    // with no scroll at all. The centered Column stays for the pure
    // rest-only hollow, which always fits.
    if (cramped || forgeable.isNotEmpty) {
      return ScrollComfort(
        child: ListView(
          padding: const EdgeInsets.only(bottom: Space.l),
          children: [
            ...prose,
            restButton,
            if (temperButton != null) temperButton,
            if (temperButton != null) const SizedBox(height: Space.m),
            if (forgeable.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.l),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: forgeChildren,
                ),
              ),
          ],
        ),
      );
    }
    return Column(
      children: [
        ...prose,
        const Spacer(),
        restButton,
        if (temperButton != null) temperButton,
        if (temperButton != null) const SizedBox(height: Space.m),
        const Spacer(),
      ],
    );
  }

  Widget _forgeRow(Map? run, String id, int index) {
    final def = resolveRunDie(run, id).def;
    final into = def.forgeTo.first;
    // Compact chips + dense button: the full-size row overflowed 320dp
    // phones by ~9px (many-dice layout sweep 2026-07-24).
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _chip(id, run),
              const Icon(
                Icons.arrow_forward,
                size: 16,
                color: EmberColors.ember,
              ),
              _chip(into, null),
              const Spacer(),
              EmberButton(
                'Forge',
                dense: true,
                onTap: () => _forge(run, id, index, into),
              ),
            ],
          ),
          const SizedBox(height: Space.xs),
          // Full-width caption line: squeezed beside the button it wrapped
          // mid-word on 320dp phones.
          Text(
            '${def.name} → ${dieDef(into).name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EmberText.label,
          ),
          // v0.97.0 The Counted Forge: when either side carries mods, the
          // row states what actually changes — the same dieFacts sentence
          // the reward/shop/boon pickers use, before and after. Plain
          // size-only forges stay quiet: the chips' own d-labels already
          // count that, and restating it three times is noise.
          if (def.mods.isNotEmpty || dieDef(into).mods.isNotEmpty) ...[
            const SizedBox(height: Space.xs),
            Text(
              '${dieFacts(def)}  →  ${dieFacts(dieDef(into))}',
              key: ValueKey('forge-facts-$index'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: EmberText.micro,
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(String id, Map? run) => SizedBox(
    width: 48,
    height: 60,
    child: FittedBox(
      fit: BoxFit.contain,
      child: DieChip(id, run: run, skin: c.activeRunSkin),
    ),
  );
}

// ---------------------------------------------------------------------------
// Shop
// ---------------------------------------------------------------------------
