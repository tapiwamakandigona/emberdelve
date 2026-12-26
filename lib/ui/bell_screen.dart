import 'package:flutter/material.dart';
import '../game/bell.dart';
import '../game/controller.dart';
import '../telemetry/telemetry_service.dart';
import 'bell_art.dart';
import 'forge_sheet.dart';

const _gold = Color(0xffffc475),
    _mint = Color(0xff89ecd7),
    _rose = Color(0xffff9c86),
    _dark = Color(0xff100e1e);

class BellScreen extends StatefulWidget {
  const BellScreen(this.controller, {super.key});
  final GameController controller;
  @override
  State<BellScreen> createState() => _BellScreenState();
}

class _BellScreenState extends State<BellScreen> {
  BellRun r = BellRun(24);
  int rolls = 0;
  bool replayed = false;
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void sound(String id) {
    widget.controller.audio?.playSfx(id);
  }

  void next(VoidCallback action) {
    setState(() {
      action();
      rolls++;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void restart(int seed, bool eclipse, {bool shade = false}) {
    if (!replayed && (r.stage == Stage.won || r.stage == Stage.lost)) {
      TelemetryService.instance.logEvent('bell_second_start', {
        'eclipse': eclipse ? 1 : 0,
      });
    }
    if (r.stage == Stage.won || r.stage == Stage.lost) replayed = true;
    next(() => r = BellRun(seed, eclipse: eclipse, shade: shade));
    sound('dice_roll');
  }

  @override
  void initState() {
    super.initState();
    TelemetryService.instance.logEvent('bell_enter', null);
  }

  void resolve() {
    if (r.combos == 0 && r.preview.bonus > 0) {
      TelemetryService.instance.logEvent('bell_first_combo', {
        'type': r.preview.chord,
      });
    }
    final melt = r.forged != null;
    next(r.resolve);
    if (r.stage == Stage.won || r.stage == Stage.lost) {
      TelemetryService.instance.logEvent('bell_end', {'result': r.stage.name});
    }
    sound(switch (r.stage) {
      Stage.won => 'victory',
      Stage.lost => 'defeat',
      Stage.fight => melt ? 'forge' : 'enemy_hit',
      _ => 'enemy_death',
    });
  }

  Widget label(
    String s, {
    Color color = Colors.white,
    double size = 14,
    bool title = false,
  }) => Text(
    s,
    textAlign: TextAlign.center,
    style: TextStyle(
      color: color,
      fontFamily: title ? 'Cinzel' : 'Inter',
      fontSize: size,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
  );
  Widget choice(String title, String detail, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: const Color(0xff221e32),
        side: const BorderSide(color: Color(0xff65506a)),
        padding: const EdgeInsets.all(13),
      ),
      child: Column(
        children: [
          label(title, color: _gold, title: true, size: 17),
          label(detail),
        ],
      ),
    ),
  );
  Duration duration(int ms) => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: ms);
  Widget column(int i) {
    final d = r.dice[i];
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: TweenAnimationBuilder<double>(
              key: ValueKey(rolls),
              tween: Tween(begin: 0, end: 1),
              duration: duration(310 + i * 60),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Transform.rotate(
                angle: (v - 1) * 1.4,
                child: Transform.scale(scale: .5 + v * .5, child: child),
              ),
              child: Semantics(
                label: 'Die ${i + 1}, $d pips',
                child: Container(
                  width: 56,
                  height: 56,
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white,
                        i == 2 && r.locked != null ? _mint : _gold,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: [
                      BoxShadow(
                        color: r.moves[i] == Cast.melt
                            ? _rose
                            : const Color(0xff996439),
                        offset: const Offset(0, 4),
                        blurRadius: r.moves[i] == Cast.melt ? 10 : 0,
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      for (int y = 0; y < 3; y++)
                        Row(
                          children: [
                            for (int x = 0; x < 3; x++)
                              SizedBox.square(
                                dimension: 14,
                                child: Center(
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          (y == 1 && x == 1 && d.isOdd ||
                                              x != 1 &&
                                                  ((x == y && d >= 2) ||
                                                      (x + y == 2 && d >= 4) ||
                                                      d == 6))
                                          ? _dark
                                          : Colors.transparent,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          for (final m in Cast.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
              child: Semantics(
                selected: r.moves[i] == m,
                label: 'Die ${i + 1}',
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                    backgroundColor: r.moves[i] == m
                        ? [_gold, _mint, _rose][m.index]
                        : const Color(0xff272438),
                  ),
                  onPressed: () {
                    setState(() => r.assign(i, m));
                    sound(m == Cast.melt ? 'forge' : 'die_assign');
                  },
                  child: label(
                    ['Hit $d', 'Ward ${r.ward(i)}', 'Melt → ${7 - d}'][m.index],
                    color: r.moves[i] == m ? _dark : Colors.white,
                    size: 13,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> fight() {
    final p = r.preview;
    final lethal = p.damage >= r.foe;
    return [
      label('${r.enemy}  ·  ${r.foe} HP', size: 20, title: true),
      label(
        'Incoming ${r.intent}${r.armor > 0
            ? "   •   Armor 3"
            : r.room == 2 && r.widow
            ? "   •   Armor 5 unless warded"
            : ""}',
        color: _rose,
        size: 16,
      ),
      const SizedBox(height: 6),
      label(
        '${r.hero}   ${r.life}/24 HP     •     Bell +${r.heat}     •     Next lead ${r.nextTone ?? '—'}',
        color: _mint,
      ),
      const SizedBox(height: 13),
      Row(children: [for (int i = 0; i < 3; i++) column(i)]),
      const SizedBox(height: 8),
      label(
        '${p.chord.isEmpty ? "" : "${p.chord} +${p.bonus}   •   "}${p.damage} damage   /   ${p.guard} ward',
        color: _gold,
        size: 16,
      ),
      label(
        lethal
            ? 'Lethal blow • their hit is cancelled'
            : p.loss >= r.life
            ? 'Fatal • lose ${p.loss} HP. Change your plan.'
            : 'Lose ${p.loss} HP   →   ${r.life - p.loss} left',
        color: lethal ? _mint : _rose,
      ),
      const SizedBox(height: 9),
      FilledButton(
        onPressed: resolve,
        style: FilledButton.styleFrom(
          backgroundColor: _gold,
          minimumSize: const Size(0, 50),
        ),
        child: label(
          lethal ? 'Finish the fight' : 'Resolve turn ${r.turn + 1}',
          color: _dark,
          title: true,
          size: 17,
        ),
      ),
      const SizedBox(height: 10),
      label(
        r.nextTone == null
            ? 'The last bell. No more rolls.'
            : r.forged == null
            ? 'Melt one die to set the next third die. Each melt adds 1 to future boss hits.'
            : 'Next hand starts with ${r.nextTone} and ends with ${r.forged}. Boss attacks gain 1.',
        color: _mint,
        size: 13,
      ),
      const SizedBox(height: 6),
      label(
        'Hit dice only • Pair +${r.pairBonus}, three alike +14, three consecutive +7.',
        size: 13,
      ),
      if (r.gift != null)
        label(
          [
            'Echo Glass • Pairs and triples gain 5',
            'Briar Ring • Reflect up to 5 blocked damage',
            'Kiln Heart • Melt grants 5 ward',
          ][r.gift!.index],
          color: _gold,
        ),
      if (r.engraving != null)
        label('Centre die • 1 and 2 become ${r.engraving}', color: _gold),
    ];
  }

  void daily() {
    final now = DateTime.now().toUtc();
    restart(now.year * 10000 + now.month * 100 + now.day, true);
  }

  List<Widget> interlude() {
    if (r.stage == Stage.chapel) {
      return [
        label('The moth’s last wish', title: true, size: 22, color: _gold),
        label(
          '“Carry my children past the Sexton.” Three eggs hum in the ashes. One will hatch.',
        ),
        for (final gift in Gift.values)
          choice(
            ['Echo Glass', 'Briar Ring', 'Kiln Heart'][gift.index],
            [
              'Pairs and triples deal 5 extra. Melt into the next lead die to set up a pair.',
              'Reflect up to 5 blocked damage per turn before armor.',
              'Melting a die grants 5 ward immediately.',
            ][gift.index],
            () {
              next(() => r.advance(relic: gift));
              sound('event_page');
            },
          ),
      ];
    }
    if (r.stage == Stage.anvil) {
      return [
        label('The tongue of the bell', title: true, size: 21, color: _gold),
        label(
          ' ${r.hero} finds the lost hammer under the altar. Recut two faces of the centre die before the last fight.',
        ),
        label(
          '${r.life} HP left   •   Boss gains +${r.heat} attack',
          color: _rose,
        ),
        choice('Mercy', 'Replace 1 and 2 with fours. Heal up to 7 HP.', () {
          next(() => r.advance(face: 4));
          sound('forge');
        }),
        choice('Wrath', 'Replace 1 and 2 with sixes. Keep your wounds.', () {
          next(() => r.advance(face: 6));
          sound('forge');
        }),
      ];
    }
    final owned = widget.controller.meta.forgeUnlocked;

    return [
      label(
        r.stage == Stage.won
            ? 'The bell falls silent'
            : '${r.enemy} silenced you',
        title: true,
        size: 21,
        color: _gold,
      ),
      label(
        r.stage == Stage.won
            ? '${r.hero} returns the stolen hour. Somewhere, a child gets one more bedtime story.'
            : '${r.foe} enemy HP remained. ${r.room == 2 && r.heat > 0 ? "Melting added ${r.heat} to each boss hit." : "Ward reduces incoming damage. A killing strike cancels the attack."}',
      ),
      label(
        '${r.combos} chords   •   ${r.heat} melts   •   Seed ${r.seed}',
        color: _mint,
      ),
      choice(
        r.shade ? 'Ira • stronger wards' : 'Nyx • pair +8, ward +1',
        r.widow
            ? 'Face the Hollow King. Survive his rising blows.'
            : 'Face the Widow. Ward to break her armor.',
        () => restart(r.eclipse ? 24 : r.seed + 1, false, shade: !r.shade),
      ),
      choice(
        'Daily eclipse',
        'Shared UTC seed • foes gain 4 HP and 2 attack. A wild opening roll.',
        daily,
      ),
      TextButton(
        onPressed: () => restart(r.seed, r.eclipse, shade: r.shade),
        child: label('Retry this seed', color: _mint),
      ),
      if (owned)
        label('Ember Forge owned • Hard and Ascension unlocked', color: _gold)
      else
        choice(
          'Ember Forge • optional',
          'This whole story is free. See Hard, Ascension and restore purchase.',
          () => showForgeSheet(
            context,
            widget.controller,
            source: 'bell_summary',
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final fighting = r.stage == Stage.fight;
    return Scaffold(
      backgroundColor: _dark,
      body: SafeArea(
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Leave expedition',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back, color: _gold),
                ),
                Expanded(
                  child: label(
                    r.eclipse ? 'Daily Eclipse' : 'The Borrowed Bell',
                    title: true,
                    color: _gold,
                    size: 17,
                  ),
                ),
                if (r.room == 0 && r.turn == 0 && fighting && !r.eclipse)
                  IconButton(
                    tooltip: 'Daily Eclipse • harder shared roll',
                    onPressed: daily,
                    icon: const Icon(Icons.nightlight_outlined, color: _mint),
                  )
                else
                  label('${r.room + 1} / 3'),
              ],
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: TweenAnimationBuilder<double>(
                key: ValueKey(rolls),
                duration: duration(450),
                tween: Tween(begin: rolls == 0 ? 0.0 : 1.0, end: 0.0),
                builder: (_, v, _) => CustomPaint(
                  painter: Belfry(r.room == 2 && r.widow ? 3 : r.room, v),
                  size: Size(
                    double.infinity,
                    (MediaQuery.sizeOf(context).height * .21).clamp(
                      90.0,
                      184.0,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 7),
            if (fighting) ...fight() else ...interlude(),
            const Divider(height: 24),
            label(r.log, color: const Color(0xffd1c8db), size: 13),
            const SizedBox(height: 6),
            label(
              'Free side story • Leaving ends this attempt. No campaign rewards.',
              size: 12,
              color: const Color(0xffbfb2c9),
            ),
          ],
        ),
      ),
    );
  }
}
