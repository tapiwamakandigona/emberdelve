// test/scroll_comfort_layout_test.dart — ScrollComfort must never set
// state inside layout.
//
// A scroll can START inside layout: when content shrinks under a scrolled
// position, RenderViewport.performLayout -> applyContentDimensions sends the
// position ballistic, and the scroll-start notification reaches
// ScrollComfort mid-frame. Calling setState there raises "Build scheduled
// during frame" (debug) and lags the fades a frame (release). The Open Door
// (2026-12) added a button to the Settings Forge row, which made this
// reachable on Settings at 320x568 / 1.3x text with the shipped fonts.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/meta/forge.dart';
import 'package:emberdelve/meta/store_service.dart';
import 'package:emberdelve/ui/settings_screen.dart';
import 'package:emberdelve/ui/theme.dart';

import 'forge_unlock_test.dart' show FakeGateway;

/// The layout only shrinks like this with the shipped fonts, not Ahem.
Future<void> loadRealFonts() async {
  Future<ByteData> asset(String path) async =>
      ByteData.sublistView(File(path).readAsBytesSync());
  final cinzel = FontLoader('Cinzel')
    ..addFont(asset('assets/fonts/Cinzel-Variable.ttf'));
  final inter = FontLoader('Inter')
    ..addFont(asset('assets/fonts/Inter-Regular.ttf'));
  await cinzel.load();
  await inter.load();
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets('Settings dragged near its end at 320px / 1.3x stays clean', (
    tester,
  ) async {
    final c = GameController();
    final store = StoreService(
      gateway: FakeGateway(
        product: const StoreProductInfo(id: forgeProductId, price: r'$3.99'),
      ),
      onEntitled: () async {},
      alreadyOwned: () => c.meta.forgeUnlocked,
    );
    await store.init();
    StoreService.instance = store;
    addTearDown(() => StoreService.instance = null);
    tester.view.physicalSize = const Size(320, 568) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEmberTheme(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.3),
          ),
          child: SettingsScreen(controller: c),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-restore')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  });
}
