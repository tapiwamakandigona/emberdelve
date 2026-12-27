// The foes' attack drawings, the loose things in a room, and the idle rest.
import 'dart:convert';
import 'dart:io';
import 'package:emberdelve/data/deep.dart';
import 'package:emberdelve/ui/art.dart';
import 'package:emberdelve/ui/quiet.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/sprites.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Width and height from a PNG header.
(int, int) pngSize(String path) {
  final b = File(path).readAsBytesSync().buffer.asByteData();
  return (b.getUint32(16), b.getUint32(20));
}

void main() {
  test('every foe has two attack drawings on its own pixel grid', () {
    final meta = SpriteMeta.parse(
      File('assets/images/sprite_meta.json').readAsStringSync(),
    );
    for (final foe in meta.enemies.values) {
      final s = foe.strike;
      expect(s, isNotNull, reason: foe.id);
      final (w, h) = pngSize(s!.assetPath);
      expect(w, 2 * (foe.frameW ~/ foe.pixelScale + 2 * s.padX), reason: foe.id);
      expect(h, foe.frameH ~/ foe.pixelScale + s.padTop, reason: foe.id);
    }
  });

  test('a long reach stops the dash sooner, never short of a third', () {
    expect(foeDash(gap: 90, bodyFront: 30, strikeFront: 30), 90);
    expect(foeDash(gap: 90, bodyFront: 30, strikeFront: 82), 60);
    expect(foeDash(gap: 90, bodyFront: 30, strikeFront: 300), 30);
  });

  test('every fighting room has props, and every Deep event a painting', () {
    for (final deep in [false, true]) {
      for (final boss in [false, true]) {
        for (final depth in [0.0, .5, .9]) {
          final id = Art.stageId(depth: depth, boss: boss, deep: deep);
          final set = sceneryFor[id]!;
          for (final p in [set.hangs, set.stands]) {
            expect(File('assets/images/props/$p.png').existsSync(), isTrue);
          }
        }
      }
    }
    for (final id in deepEvents.keys) {
      expect(File(Art.room(Art.eventScene(id)!)).existsSync(), isTrue, reason: id);
    }
    expect(utf8.decode(File('pubspec.yaml').readAsBytesSync()), contains('enemies/strike/'));
  });

  testWidgets('loops rest when idle; a touch or the game wakes them', (t) async {
    final game = ValueNotifier(0);
    late BuildContext inside;
    await t.pumpWidget(
      MaterialApp(
        home: QuietWhenIdle(
          wake: game,
          child: Builder(builder: (c) {
            inside = c;
            return const SizedBox.expand();
          }),
        ),
      ),
    );
    bool moving() => TickerMode.valuesOf(inside).enabled;
    expect(moving(), isTrue);
    await t.pump(const Duration(seconds: 26));
    await t.pump();
    expect(moving(), isFalse);
    await t.tapAt(const Offset(50, 50));
    await t.pump();
    expect(moving(), isTrue);
    await t.pump(const Duration(seconds: 26));
    await t.pump();
    game.value++;
    await t.pump();
    expect(moving(), isTrue);
  });
}
