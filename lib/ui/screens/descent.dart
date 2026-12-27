// lib/ui/screens/descent.dart — part of screens.dart (see library header there).
// The Eternal Descent outside combat: painted rooms, the door on the victory
// screen, the endings, the title entry and the record page.
part of '../screens.dart';

/// A painted scene behind a room's heading. Fades into the page so text always
/// sits on the quiet part. Decoded at the width it is drawn at.
class _RoomArt extends StatelessWidget {
  const _RoomArt(this.room, {super.key, required this.height, this.child});
  final String room;
  final double height;
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // One static mask: the scene dissolves into whatever it sits on.
    return RepaintBoundary(
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (box) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0, .5, 1],
        ).createShader(box),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeSemantics(
                child: Image.asset(
                  Art.room(room),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  cacheWidth:
                      (mq.size.width.clamp(1, 700) * mq.devicePixelRatio)
                          .round()
                          .clamp(1, 900),
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              ?child,
            ],
          ),
        ),
      ),
    );
  }
}

/// A room painted behind a whole screen's heading: top only, dimmed enough for
/// text, and absent where the screen has no space to spare.
class _RoomBackdrop extends StatelessWidget {
  const _RoomBackdrop(this.room, {this.dim = .45});
  final String room;
  final double dim;
  @override
  Widget build(BuildContext context) {
    final tall = _roomHeight(context, tall: 300);
    if (tall <= 0) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.topCenter,
      child: RepaintBoundary(
        child: _RoomArt(
          room,
          height: tall + 40,
          child: ColoredBox(color: EmberColors.bg.withValues(alpha: dim)),
        ),
      ),
    );
  }
}

/// Room for a scene on this phone. Short screens and large text get none, so
/// no decision is ever pushed below the fold.
double _roomHeight(BuildContext context, {double tall = 190}) {
  final mq = MediaQuery.of(context);
  if (mq.textScaler.scale(100) > 118) return 0;
  final spare = mq.size.height - 640;
  return spare <= 0 ? 0 : math.min(tall, 70 + spare * .9);
}

/// Shown on a won campaign: the way further down, or the end of a descent.
class _DescentPanel extends StatelessWidget {
  const _DescentPanel(this.c);
  final GameController c;

  @override
  Widget build(BuildContext context) {
    final below = c.inDeep;
    if (!below && !c.canDescend) return const SizedBox.shrink();
    final done = c.pendingEnding;
    final scene = done == null ? null : endings.firstWhere((e) => e.id == done);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.l),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: DecoratedBox(
          key: const ValueKey('descent-panel'),
          decoration: BoxDecoration(
            color: EmberColors.surface,
            border: Border.all(color: _tide.withValues(alpha: .55)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RoomArt(
                scene != null ? 'end_${scene.id}' : 'deep',
                height: scene != null ? 170 : 120,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.l,
                  0,
                  Space.l,
                  Space.l,
                ),
                child: Column(
                  children: [
                    Text(
                      scene != null
                          ? tr(context, scene.title)
                          : below
                          ? tr(context, 'What do you do with the light?')
                          : tr(context, 'The floor is hollow'),
                      style: EmberText.h2.copyWith(color: _tide),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: Space.s),
                    Text(
                      scene != null
                          ? scene.text
                          : below
                          ? tr(
                              context,
                              'Fathom {n} is behind you. Choose how this one ends.',
                              args: {'n': c.fathom},
                            )
                          : tr(
                              context,
                              'Your win is banked. Below is a drowned city where dice you leave unspent come back stronger. Same dice, full health, nothing to lose.',
                            ),
                      style: EmberText.body,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: Space.m),
                    if (below && scene == null)
                      for (final e in endings)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Space.s),
                          child: SizedBox(
                            width: double.infinity,
                            child: EmberButton(
                              c.endingOpen(e.id)
                                  ? tr(context, e.choice)
                                  : tr(
                                      context,
                                      'Memories found: {n} of 3',
                                      args: {'n': c.memoriesFound},
                                    ),
                              key: ValueKey('ending-${e.id}'),
                              icon: c.endingOpen(e.id) ? null : Icons.lock,
                              onTap: c.endingOpen(e.id)
                                  ? () => c.chooseEnding(e.id)
                                  : null,
                            ),
                          ),
                        ),
                    if (below)
                      SizedBox(
                        width: double.infinity,
                        child: EmberButton(
                          tr(
                            context,
                            'Sink to fathom {n}',
                            args: {'n': c.fathom + 1},
                          ),
                          key: const ValueKey('descend'),
                          icon: Icons.south,
                          onTap: c.descend,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The win screen's one decision, pinned under the thumb on every phone. The
/// offer ends with this screen, so walking away from it takes two taps.
class _DescendOrDelve extends StatelessWidget {
  const _DescendOrDelve(this.c);
  final GameController c;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      EmberButton(
        tr(context, 'Descend'),
        key: const ValueKey('descend'),
        primary: true,
        icon: Icons.south,
        onTap: c.descend,
      ),
      const SizedBox(height: Space.s),
      ConfirmTap(
        onConfirmed: c.delveAgain,
        builder: (context, armed, tap) => EmberButton(
          armed ? 'Leave the Descent? Tap again' : 'Delve again',
          key: const ValueKey('delve-again'),
          ghost: !armed,
          dense: true,
          onTap: tap,
        ),
      ),
    ],
  );
}

/// Title entry. Locked players see nothing: a door they cannot open yet would
/// only make the first delve feel small.
class _EternalEntry extends StatelessWidget {
  const _EternalEntry(this.c);
  final GameController c;
  @override
  Widget build(BuildContext context) {
    if (!c.deepOpen) return const SizedBox.shrink();
    final best = c.deepStat('deep_fathom');
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: Semantics(
        button: true,
        label: 'Eternal Descent',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('eternal-entry'),
          onTap: () {
            AudioService.instance?.playSfx('ui_tap');
            Navigator.of(context).push(emberRoute((_) => DescentScreen(c)));
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 72),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _tide.withValues(alpha: .6)),
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF07171A),
                image: DecorationImage(
                  image: ResizeImage(AssetImage(Art.stage('deep')), width: 720),
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -.3),
                  opacity: .55,
                ),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: Space.l,
                vertical: Space.m,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            tr(context, 'The Eternal Descent'),
                            style: EmberText.h2.copyWith(color: _tide),
                          ),
                        ),
                        Text(
                          best > 0
                              ? tr(
                                  context,
                                  'Deepest fathom {n}',
                                  args: {'n': best},
                                )
                              : tr(context, 'A city under the last door'),
                          style: EmberText.label.copyWith(
                            color: EmberColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.south, color: _tide),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Start a descent, read the rule, and see what the city has given up so far.
class DescentScreen extends StatefulWidget {
  const DescentScreen(this.c, {super.key});
  final GameController c;
  @override
  State<DescentScreen> createState() => _DescentScreenState();
}

class _DescentScreenState extends State<DescentScreen> {
  late String who = () {
    final m = widget.c.meta;
    final last = m.runHistory.isNotEmpty
        ? m.runHistory.first['character'] as String?
        : null;
    return last != null && m.isUnlocked(last) ? last : defaultCharacter;
  }();

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final m = c.meta;
    final cast = [
      for (final id in [...charactersOrder, ...deepCharactersOrder])
        if (m.isUnlocked(id)) id,
    ];
    final felled = [
      for (final id in deepEnemiesOrder)
        if ((m.enemyMet[id] ?? 0) > 0) id,
    ];
    final def = characterDef(who);
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(tr(context, 'The Eternal Descent'), style: EmberText.h2),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: ContentClamp(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _RoomArt('deep', height: 170),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.l,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              tr(
                                context,
                                'Down here a die can wait. Keep up to two each turn: they hold their face and gain +3 Echo, twice at most. Some foes feed on what you keep.',
                              ),
                              style: EmberText.body,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: Space.l),
                            Text(
                              tr(context, 'WHO GOES DOWN'),
                              style: EmberText.micro,
                            ),
                            const SizedBox(height: Space.s),
                            SizedBox(
                              height: 96,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: cast.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: Space.s),
                                itemBuilder: (_, i) => _face(cast[i]),
                              ),
                            ),
                            const SizedBox(height: Space.s),
                            Text(
                              '${m.nameFor(who)}  ·  ${def.maxHp} HP',
                              style: EmberText.h2,
                            ),
                            Text(def.text, style: EmberText.bodyDim),
                            const SizedBox(height: Space.m),
                            Wrap(
                              spacing: Space.xs,
                              runSpacing: Space.xs,
                              children: [
                                for (final d in [
                                  ...def.startDice,
                                  ...eternalKit,
                                ])
                                  SizedBox(
                                    width: 46,
                                    height: 58,
                                    child: FittedBox(
                                      child: DieChip(d, skin: m.skinFor(who)),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: Space.l),
                            _record(context),
                            const SizedBox(height: Space.l),
                            Text(
                              tr(context, 'SEEN BELOW'),
                              style: EmberText.micro,
                            ),
                            const SizedBox(height: Space.s),
                            if (felled.isEmpty)
                              Text(
                                tr(context, 'Nothing yet. It has seen you.'),
                                style: EmberText.bodyDim,
                              ),
                            for (final id in felled) _foe(id),
                            const SizedBox(height: Space.xl),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.l,
                Space.s,
                Space.l,
                Space.l,
              ),
              child: ContentClamp(
                child: SizedBox(
                  width: double.infinity,
                  child: EmberButton(
                    tr(context, 'Descend'),
                    key: const ValueKey('start-eternal'),
                    primary: true,
                    icon: Icons.south,
                    onTap: () {
                      Navigator.of(context).pop();
                      c.startEternal(character: who);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _face(String id) {
    final on = id == who;
    return Semantics(
      button: true,
      selected: on,
      label: widget.c.meta.nameFor(id),
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('descend-as-$id'),
        onTap: () {
          AudioService.instance?.playSfx('ui_tap');
          setState(() => who = id);
        },
        child: Container(
          width: 74,
          padding: const EdgeInsets.all(Space.s),
          decoration: BoxDecoration(
            color: on ? const Color(0xFF0E2B2D) : EmberColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: on ? _tide : EmberColors.line,
              width: on ? 2 : 1,
            ),
          ),
          child: SpriteView(
            id,
            height: 72,
            animate: false,
            dye: Art.dyeFilter(widget.c.meta.dyeFor(id)),
          ),
        ),
      ),
    );
  }

  Widget _record(BuildContext context) {
    final c = widget.c;
    Widget cell(String label, String value) => Expanded(
      child: Column(
        children: [
          FittedBox(child: Text(value, style: EmberText.value)),
          Text(
            tr(context, label),
            style: EmberText.micro,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
    return Panel(
      child: Column(
        children: [
          Row(
            children: [
              cell('FATHOM', '${c.deepStat('deep_fathom')}'),
              cell('DESCENTS', '${c.deepStat('deep_runs')}'),
              cell('MEMORIES', '${c.memoriesFound}/3'),
            ],
          ),
          const Divider(color: EmberColors.line, height: Space.xl),
          for (var i = 1; i <= deepMemories.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Opacity(
                    opacity: c.deepStat('memory_$i') > 0 ? 1 : .25,
                    child: Image.asset(
                      Art.relicIcon('memory'),
                      width: 26,
                      height: 26,
                    ),
                  ),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Text(
                      c.deepStat('memory_$i') > 0
                          ? deepMemories[i - 1]
                          : i == 3
                          ? tr(
                              context,
                              'Something listens for a die that rings.',
                            )
                          : tr(context, 'Not found yet.'),
                      style: EmberText.bodyDim,
                    ),
                  ),
                ],
              ),
            ),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            alignment: WrapAlignment.center,
            children: [
              for (final e in endings)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.m,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: c.deepStat('ending_${e.id}') > 0
                          ? _ring
                          : EmberColors.line,
                    ),
                  ),
                  child: Text(
                    c.deepStat('ending_${e.id}') > 0
                        ? tr(context, e.title)
                        : tr(context, 'An ending'),
                    style: EmberText.label,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _foe(String id) {
    final m = widget.c.meta;
    final def = deepEnemies[id]!;
    final foe = deepFoes[id]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s),
      child: Panel(
        child: Row(
          children: [
            SizedBox(
              width: 72,
              height: 64,
              child: FittedBox(
                child: SpriteView(id, height: 64, animate: false),
              ),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    def.name,
                    style: EmberText.h2.copyWith(
                      color: def.boss
                          ? _ring
                          : def.elite
                          ? EmberColors.kindElite
                          : EmberColors.textPrimary,
                    ),
                  ),
                  Text(foe.line, style: EmberText.bodyDim),
                  Text(
                    'MET ${m.enemyMet[id] ?? 0} · FELLED ${m.enemyFelled[id] ?? 0}',
                    style: EmberText.micro,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What decided the run: three facts from the last fight and the pool. Facts
/// only, worked out from the finished sim, never advice it cannot support.
List<String> runReading(Sim sim) {
  final run = sim.run;
  if (run == null) return const [];
  final out = <String>[];
  final p = sim.player;
  final foe = sim.enemy;
  if (sim.phase == 'run_lost' && foe != null) {
    final left = (foe['hp'] as int).clamp(0, 1 << 30);
    out.add(
      '${foe['name']} had $left of ${foe['max_hp']} HP left on turn ${sim.turn}.',
    );
    final intent = foe['intent'] as Map;
    if (const {'attack', 'attack_block', 'charge'}.contains(intent['kind'])) {
      final rolled = (p['rolled'] as List?)?.cast<int>() ?? const [];
      final used = p['assigned'] as Map? ?? const {};
      var spare = 0;
      for (var i = 1; i <= rolled.length; i++) {
        if (used['$i'] == null || used['$i'] == 'keep') spare++;
      }
      out.add(
        'The last blow was ${intent['amount']}.'
        '${spare > 0 ? ' You had $spare unspent ${spare == 1 ? 'die' : 'dice'}.' : ' Every die was spent.'}',
      );
    }
  }
  final dice = (p['dice'] as List).cast<String>();
  final sizes = [for (final d in dice) resolveRunDie(run, d).def.size];
  final mean = sizes.isEmpty
      ? 0.0
      : sizes.reduce((a, b) => a + b) / sizes.length;
  out.add(
    'You finished with ${dice.length} dice, average d${mean.toStringAsFixed(1)}, '
    'and ${(run['relics'] as List).length} relics.',
  );
  return out;
}
