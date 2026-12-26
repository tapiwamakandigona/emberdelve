// tool/open_door_visual_test.dart — manual Before/After plates for
// The Open Door (2026-12): the title's named-lock line (now a door to the
// Ember Forge) and the Settings Forge row (now with a way in, not only
// Restore). Not part of CI.   flutter test tool/open_door_visual_test.dart
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show FontLoader;

import 'package:emberdelve/data/news.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/tips.dart' show ContextTips;
import 'package:emberdelve/game/tour.dart' show tourVersion;
import 'package:emberdelve/meta/forge.dart';
import 'package:emberdelve/meta/store_service.dart';
import 'package:emberdelve/ui/screens.dart';
import 'package:emberdelve/ui/settings_screen.dart';
import 'package:emberdelve/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const outDir = 'build/open_door_visual';

/// A store that reached Play and knows the price.
class _ReadyGateway implements StoreGateway {
  final _c = StreamController<List<StorePurchaseEvent>>.broadcast();
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<StoreProductInfo?> queryProduct(String id) async =>
      const StoreProductInfo(id: forgeProductId, price: r'$3.99');
  @override
  Future<void> buy(String id) async {}
  @override
  Future<void> restore() async {}
  @override
  Stream<List<StorePurchaseEvent>> get purchases => _c.stream;
  @override
  Future<void> complete(StorePurchaseEvent event) async {}
}

Future<void> loadRealFonts() async {
  Future<ByteData> asset(String path) async =>
      ByteData.sublistView(File(path).readAsBytesSync());
  final cinzel = FontLoader('Cinzel')
    ..addFont(asset('assets/fonts/Cinzel-Variable.ttf'));
  final inter = FontLoader('Inter')
    ..addFont(asset('assets/fonts/Inter-Regular.ttf'));
  await cinzel.load();
  await inter.load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final f = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (f.existsSync()) {
      final icons = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await icons.load();
    }
  }
}

GameController quietController() {
  final c = GameController();
  c.meta
    ..tourSeenVersion = tourVersion
    ..tutorialSeen = true
    ..tipsSeen.addAll(ContextTips.all)
    ..lastSeenNewsVersion = currentAppVersion
    ..runsPlayed = 3
    ..difficultyChosen = true;
  return c;
}

Widget settingsFor(GameController c) => SettingsScreen(controller: c);

Future<void> capture(
  WidgetTester tester,
  Size logical,
  double textScale,
  String name, {
  required bool settings,
  bool tapDoor = false,
}) async {
  tester.view.physicalSize = logical * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final c = quietController();
  final store = StoreService(
    gateway: _ReadyGateway(),
    onEntitled: () async {},
    alreadyOwned: () => c.meta.forgeUnlocked,
  );
  await store.init();
  StoreService.instance = store;
  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildEmberTheme(),
        home: MediaQuery(
          data: MediaQueryData(
            size: logical,
            textScaler: TextScaler.linear(textScale),
          ),
          child: settings ? settingsFor(c) : GameRoot(c),
        ),
      ),
    ),
  );
  await tester.binding.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 400)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  final target = find.byKey(
    ValueKey(settings ? 'settings-restore' : 'difficulty-hard'),
  );
  await tester.scrollUntilVisible(
    target,
    120,
    scrollable: find.byType(Scrollable).first,
  );
  if (settings) {
    // Bring the whole Forge row (and anything under it) into the middle.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
  }
  await tester.pump(const Duration(milliseconds: 300));
  if (tapDoor) {
    final door = find.byKey(
      ValueKey(settings ? 'settings-forge-open' : 'forge-hint'),
    );
    if (door.evaluate().isNotEmpty) await tester.tap(door);
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.binding.runAsync(
    () => boundary.toImage(pixelRatio: 2),
  );
  final bytes = await tester.binding.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  File('$outDir/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
  StoreService.instance = null;
}

void main() {
  setUpAll(loadRealFonts);
  testWidgets('plates', (tester) async {
    await capture(
      tester,
      const Size(412, 915),
      1.0,
      'title_412x915',
      settings: false,
    );
    await capture(
      tester,
      const Size(320, 568),
      1.3,
      'title_320x568_1_3x',
      settings: false,
    );
    await capture(
      tester,
      const Size(412, 915),
      1.0,
      'title_tap_line_412x915',
      settings: false,
      tapDoor: true,
    );
    await capture(
      tester,
      const Size(412, 915),
      1.0,
      'settings_412x915',
      settings: true,
    );
    await capture(
      tester,
      const Size(320, 568),
      1.3,
      'settings_320x568_1_3x',
      settings: true,
    );
    await capture(
      tester,
      const Size(412, 915),
      1.0,
      'settings_tap_button_412x915',
      settings: true,
      tapDoor: true,
    );
  });
}
