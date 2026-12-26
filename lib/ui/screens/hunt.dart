part of '../screens.dart';

const _oathColors = [Color(0xffff9c75), Color(0xff86e2ea), Color(0xffe8abff)];

class _Seal extends StatelessWidget {
  const _Seal(this.oath, this.lit, {this.size = 44});
  final Oath oath;
  final bool lit;
  final double size;
  @override
  Widget build(BuildContext context) {
    final color = _oathColors[oath.index];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: lit ? .43 : .17),
            EmberColors.bg,
          ],
        ),
        border: Border.all(
          color: lit ? EmberColors.gold : color.withValues(alpha: .45),
          width: lit ? 2 : 1,
        ),
        boxShadow: lit
            ? [BoxShadow(color: color.withValues(alpha: .28), blurRadius: 12)]
            : null,
      ),
      child: oath == Oath.moth
          ? CustomPaint(painter: _MothCrest(color))
          : Icon(
              oath == Oath.fang ? Icons.bolt : Icons.shield_moon,
              color: color,
              size: size * .6,
            ),
    );
  }
}

class _OathChoice extends StatelessWidget {
  const _OathChoice(this.c);
  final GameController c;
  @override
  Widget build(BuildContext context) {
    final hunt = c.hunt!;
    final relic = hunt.relic;
    final stats = c.meta.bountyStats;
    return Center(
      child: TextButton.icon(
        key: const ValueKey('choose-oath'),
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: _Seal(relic, relic.mastered(stats), size: 28),
        label: Text(
          '${relic.title}  ·  ${hunt.awake
              ? (hunt.wild ? "Wildfire" : "Awake")
              : hunt.eligible
              ? "Relics + Wildfire"
              : "Choose goal"}  ›',
          style: EmberText.body.copyWith(color: _oathColors[relic.index]),
        ),
        onPressed: () async {
          var wild = hunt.wild;
          final pick = await showModalBottomSheet<Oath>(
            context: context,
            backgroundColor: EmberColors.bg,
            useSafeArea: true,
            isScrollControlled: true,
            builder: (ctx) => SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Oath relics', style: EmberText.h2),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    Text(
                      hunt.eligible
                          ? 'Pick a relic to awaken its power and the boss’s second phase. Classic rules keep goals without powers. Boss feats count twice.'
                          : 'Score challenge only. Reach the goal to gild your crest. Boss feats count twice.',
                      style: EmberText.bodyDim,
                    ),
                    if (hunt.eligible)
                      StatefulBuilder(
                        builder: (ctx, refresh) => _WildChoice(
                          c,
                          wild,
                          (value) => refresh(() => wild = value),
                        ),
                      ),
                    if (hunt.eligible && hunt.awake)
                      TextButton(
                        onPressed: () {
                          c.selectOath(hunt.relic, awaken: false);
                          Navigator.pop(ctx);
                        },
                        child: const Text('Return to classic rules'),
                      ),
                    for (final o in Oath.values)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: OutlinedButton(
                          key: ValueKey('oath-${o.name}'),
                          onPressed: () => Navigator.pop(ctx, o),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.all(12),
                            side: BorderSide(
                              color: o == relic
                                  ? _oathColors[o.index]
                                  : EmberColors.line,
                            ),
                          ),
                          child: Row(
                            children: [
                              _Seal(o, o.mastered(stats)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      o.title,
                                      style: EmberText.h2.copyWith(
                                        color: _oathColors[o.index],
                                      ),
                                    ),
                                    if (hunt.eligible)
                                      Text(
                                        '${o.power}  Wildfire ×2 • ${catalyst(o)}',
                                        style: EmberText.bodyDim,
                                      ),
                                    Text(
                                      '${o.task} · ${o.target}',
                                      style: EmberText.body,
                                    ),
                                    Text(
                                      '${o == featured(hunt.day) ? "TODAY ×2   " : ""}BEST ${stats[o.bestKey] ?? 0}${o.mastered(stats) ? "  •  GILDED" : ""}',
                                      style: EmberText.micro.copyWith(
                                        color: EmberColors.gold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      'Tomorrow’s double score • ${featured(hunt.day + 1).title}',
                      style: EmberText.bodyDim,
                    ),
                    const Text(
                      'Each featured goal lights one star per day. Keep every star. No streak required.',
                      style: EmberText.bodyDim,
                    ),
                  ],
                ),
              ),
            ),
          );
          if (pick != null && context.mounted) c.selectOath(pick, wild: wild);
        },
      ),
    );
  }
}

class _HuntReport extends StatelessWidget {
  const _HuntReport(this.c);
  final GameController c;
  @override
  Widget build(BuildContext context) {
    final hunt = c.hunt!, o = hunt.relic;
    final stats = c.meta.bountyStats;
    final next = featured(huntDay(DateTime.now()) + 1);
    return Panel(
      key: const ValueKey('hunt-report'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Seal(o, o.mastered(stats)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  hunt.earned ? 'Gilded • ${o.title}' : o.title,
                  style: EmberText.h2.copyWith(color: _oathColors[o.index]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('${o.task}   ${hunt.marks}/${o.target}', style: EmberText.body),
          Text(
            'Score ${hunt.score}   •   Best ${stats["hunt_record"] ?? 0}   •   Stars ${stats["hunt_days"] ?? 0}',
            style: EmberText.label.copyWith(color: EmberColors.gold),
          ),
          if (hunt.wild)
            Text(
              'Wildfire • Best spent +${hunt.best} • Delver record +${stats["wild_best_${c.sim?.run?['character']}"] ?? 0}',
              style: EmberText.body,
            ),
          const Divider(),
          Text('Tomorrow ×2 • ${next.title}', style: EmberText.label),
          Text(
            '${next.task} · ${next.target}. Boss feats count twice.',
            style: EmberText.bodyDim,
          ),
        ],
      ),
    );
  }
}

String _moveName(Map move) {
  final n = move['amount'];
  return switch (move['kind']) {
    'attack' => 'Hit $n',
    'attack_block' => 'Hit $n + guard ${move["block"]}',
    'block' => 'Guard $n',
    'charge' => 'Charge $n • Break ${move["threshold"]}',
    'counter' => 'Counter $n',
    'stagger' => 'Stagger',
    _ => 'Unknown',
  };
}

/// Use the encounter's public, scaled pattern, including charge interruptions.
List<String> _rhythm(Map foe, Act? upcoming) {
  final pattern = foe['pattern'] as List?;
  final now = _moveName(foe['intent'] as Map? ?? const {});
  if (upcoming != null) return [now, ...upcoming.moves.take(2).map(_moveName)];
  if (pattern == null || pattern.isEmpty) return [now];
  final i = (foe['pattern_index'] as int? ?? 1) % pattern.length;
  return [
    now,
    _moveName(pattern[i]),
    _moveName(pattern[(i + 1) % pattern.length]),
  ];
}

String _challenge(Map foe) {
  final low = (foe['hp'] as int) * 2 <= (foe['max_hp'] as int);
  return switch (foe['id']) {
    'ashen_colossus' =>
      low
          ? 'The furnace is bare. Finish it before the shell closes.'
          : 'The mountain kneels, then strikes. Save a ward for the third beat.',
    'ember_tyrant' => '“I buried the last crown with its king.”',
    'pyre_matriarch' => '“My daughters know the scent of your fire.”',
    'cinder_hierophant' => '“A prayer for every coal you stole.”',
    'the_bellows' => 'The lung of the mountain draws breath.',
    'ashfall_twins' => '“You guard against one. There are two.”',
    'slag_regent' => '“Kneel. The floor is still warm.”',
    'hearthless_king' => '“One little flame against an endless winter.”',
    'cinder_marshal' => 'Two shield blows. Then the execution stroke.',
    'clinker_ogre' => 'The club rises. Its guard leaves an opening.',
    'slag_snail' => 'Burn slips past the shell. Look for three alike.',
    'char_sprite' => 'The Sprite hides behind a shield every other beat.',
    _ => switch (foe['intent']?['kind']) {
      'charge' => 'Break the charge with damage before it lands.',
      'counter' => 'Each attack invites a counter. Favour heavier blows.',
      'block' => 'Spend on damage before the shield goes up.',
      _ => 'Watch the pattern. Find your opening.',
    },
  };
}

void _fieldNotes(BuildContext context, GameController c) {
  final foe = c.sim?.enemy;
  if (foe == null) return;
  final hunt = c.hunt;
  final upcoming = hunt?.wild == true && foe['boss'] == true && foe['act'] == null
      ? secondAct(foe)
      : null;
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: EmberColors.bg,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr(ctx, foe['name'] as String),
                    style: EmberText.h2,
                  ),
                ),
                IconButton(
                  key: const ValueKey('close-foe'),
                  tooltip: 'Close',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            if (hunt?.wild == true) _WildGuide(c),
            if (foe['act'] != null) ...[
              Text(
                foe['acts'] == null
                    ? 'Phase II • ${foe["act"]}'
                    : 'Act ${(foe['act_no'] as int? ?? 0) + 1} • ${foe["act"]}',
                style: EmberText.h2.copyWith(color: EmberColors.gold),
              ),
              Text(foe['act_tip'] as String, style: EmberText.body),
            ] else ...[
              if (upcoming == null)
                Text(
                  deepFoes[foe['id']]?.line ?? _challenge(foe),
                  style: EmberText.body,
                ),
              if (hunt?.awake == true && foe['boss'] == true)
                Text(
                  upcoming != null
                      ? 'Crown guard absorbs the next ${foe['block']} damage, this turn only. Then ${upcoming.name} opens. ${upcoming.tip}'
                      : 'At half HP the next turn opens with ${secondAct(foe)?.name}. The pattern below changes.',
                  style: EmberText.bodyDim,
                ),
            ],
            if (foeRule(ctx, foe) case final rule?)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  rule,
                  style: EmberText.label.copyWith(color: _tide),
                ),
              ),
            const SizedBox(height: 18),
            for (final (i, move) in _rhythm(foe, upcoming).indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 76,
                      child: Text(
                        const ['NOW', 'NEXT', 'THEN'][i],
                        style: EmberText.micro,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        move,
                        style: EmberText.h2.copyWith(
                          color: i == 0
                              ? EmberColors.gold
                              : EmberColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (hunt?.awake == true &&
                foe['id'] == 'ashen_colossus' &&
                rubbleLimit((c.sim!.player['dice'] as List).length) > 0)
              Text(
                'Rubble • When the Colossus raises guard, take half as block next turn. Your pool can shelter for up to ${rubbleLimit((c.sim!.player["dice"] as List).length)} block.',
                style: EmberText.bodyDim,
              ),
            if (foe['intent']['kind'] == 'charge')
              Text(
                'To stagger now, deal ${(foe["block"] as int) + (foe["intent"]["threshold"] as int) - (foe["charge_taken"] as int? ?? 0)} damage with dice, including ${foe["block"]} guard.',
                style: EmberText.bodyDim,
              ),
            if (hunt != null) ...[
              const Divider(height: 28),
              Row(
                children: [
                  _Seal(
                    hunt.relic,
                    hunt.marks >= hunt.relic.target ||
                        hunt.relic.mastered(c.meta.bountyStats),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hunt.marks >= hunt.relic.target
                              ? '${hunt.relic.title} • ${hunt.marks} marks'
                              : '${hunt.relic.title}    ${hunt.marks}/${hunt.relic.target}',
                          style: EmberText.h2,
                        ),
                        Text(
                          hunt.awake ? hunt.relic.power : hunt.relic.task,
                          style: EmberText.bodyDim,
                        ),
                        if (foe['boss'] == true)
                          const Text(
                            'Boss • Each feat counts twice',
                            style: EmberText.label,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

void _paintRift(Canvas canvas, Size size, {bool soft = false}) {
  final w = size.width, h = size.height;
  final sky = Rect.fromLTWH(0, 0, w, h * .59);
  canvas.drawRect(
    sky,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: soft
            ? const [Color(0x66b41838), Color(0x00ff8236)]
            : const [Color(0x88b41838), Color(0x22ff8236)],
      ).createShader(sky),
  );
  for (final x in [.14, .36, .62, .9]) {
    final dir = x < .5 ? 1 : -1;
    final path = Path()
      ..moveTo(w * x, 0)
      ..relativeLineTo(dir * 12, h * .14)
      ..relativeLineTo(-dir * 7, h * .04)
      ..relativeLineTo(dir * 19, h * .19)
      ..relativeLineTo(-dir * 4, h * .04)
      ..relativeLineTo(dir * 9, h * .14);
    final fire = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xaaff652a)
      ..strokeWidth = 5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawPath(path, fire);
    canvas.drawPath(
      path,
      fire
        ..maskFilter = null
        ..strokeWidth = 1
        ..color = const Color(0xaaffd590),
    );
  }
}

class _MothCrest extends CustomPainter {
  const _MothCrest(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 40, size.height / 40);
    final ink = Paint()..color = color;
    canvas.drawOval(const Rect.fromLTWH(18.6, 14, 2.8, 14), ink);
    for (final sign in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(20, 0);
      canvas.scale(sign, 1);
      final wing = Path()
        ..moveTo(1, 17)
        ..quadraticBezierTo(7, 10, 14, 12)
        ..quadraticBezierTo(13, 21, 5, 21)
        ..quadraticBezierTo(12, 23, 8, 31)
        ..quadraticBezierTo(1, 27, 1, 17)
        ..close();
      canvas.drawPath(wing, ink);
      canvas.drawCircle(
        const Offset(8, 16.5),
        1.7,
        Paint()..color = EmberColors.bg,
      );
      canvas.drawLine(
        const Offset(0, 16),
        const Offset(4, 10),
        ink..strokeWidth = 1,
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MothCrest old) => old.color != color;
}
