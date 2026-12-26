import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:emberdelve/data/finishes.dart';
import 'package:emberdelve/game/controller.dart';
import 'package:emberdelve/game/draft.dart';
import 'package:emberdelve/game/hunt.dart';
import 'package:emberdelve/meta/store_service.dart';
import 'package:emberdelve/meta/forge.dart';
import 'package:emberdelve/sim/autoplay.dart';
import 'package:emberdelve/sim/sim.dart';
import 'forge_unlock_test.dart' show FakeGateway;

class Catalog extends FakeGateway {
  @override
  Future<StoreProductInfo?> queryProduct(String id) async =>
      StoreProductInfo(id: id, price: '£2.49');
}

Future<void> settle([bool Function()? done]) async {
  for (var i = 0; i < 200; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (done == null || done()) return;
  }
  fail('Delivery timed out');
}

void main() {
  test(
    'Candidate probabilities are conditional on its own face, no RNG consumed',
    () {
      final s = Sim(19)..apply({'type': 'start_run'});
      s.player['dice'] = ['d6', 'd6'];
      final hash = s.stateHash();
      final fit = draftFit(s, 'd6');
      expect(fit.pair, closeTo(11 / 36, 1e-9));
      expect(fit.triple, closeTo(1 / 36, 1e-9));
      expect(draftFit(s, 'd12').pair, closeTo(11 / 72, 1e-9));
      expect(s.stateHash(), hash);
    },
  );
  test('Bottle survives saving and applies once at next encounter', () async {
    final c = GameController()..debugNextRunSeed = 48;
    c.startRun(boons: true, character: 'warden');
    c.selectOath(Oath.moth);
    c.apply({'type': 'choose_boon', 'index': 2});
    c.apply({'type': 'choose_node', 'node': 5});
    for (int i = 0; i < 200 && c.phase != 'reward'; i++) {
      c.apply(botCmd(c.sim!)!);
    }
    expect(c.phase, 'reward');
    c.apply({'type': 'choose_reward', 'index': 0});
    c.hunt = Hunt.restore(c.hunt!.save());
    expect(c.hunt!.bottled, true);
    c.apply({'type': 'choose_node', 'node': 7});
    expect(c.sim!.player['block'], 10);
    expect(c.sim!.player['free_reroll'], true);
    expect(c.hunt!.bottled, false);
    await c.flushSaves();
  });
  test(
    'Store errors and failed delivery never acknowledge a missing grant',
    () async {
      final gateway = Catalog();
      final store = StoreService(
        gateway: gateway,
        onEntitled: () async {},
        alreadyOwned: () => true,
        grantPack: (_) async {
          throw const FileSystemException('Storage unavailable');
        },
        ownsPack: (_) => false,
        salesEnabled: true,
      );
      await store.init();
      final id = finishPacks.keys.first;
      await settle(() => store.prices.containsKey(id));
      await store.buyPack(id);
      gateway.emit(
        StorePurchaseStatus.error,
        productId: id,
        needsCompletion: false,
      );
      await settle(() => store.pendingPacks.isEmpty);
      expect(store.packMessage, contains('not confirmed'));
      await store.buyPack(id);
      gateway.emit(StorePurchaseStatus.purchased, productId: id);
      await settle(() => store.pendingPacks.isEmpty);
      expect(store.packMessage, contains('retry'));
      expect(gateway.completed, isEmpty);
      await store.dispose();
    },
  );
  test('Preview build cannot initiate a purchase', () async {
    final gateway = Catalog();
    final store = StoreService(
      gateway: gateway,
      onEntitled: () async {},
      alreadyOwned: () => false,
      grantPack: (_) async {},
      ownsPack: (_) => false,
      salesEnabled: false,
    );
    await store.init();
    await store.buyPack(finishPacks.keys.first);
    expect(gateway.calls.where((s) => s.startsWith('buy:')), isEmpty);
    await store.dispose();
  });
  test(
    'Pack delivery is isolated from Forge, persisted, restorable and gated',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      final c = GameController(saveDirOverride: dir.path);
      final gateway = Catalog();
      final store = StoreService(
        gateway: gateway,
        onEntitled: () async {
          fail('forge entitlement leaked');
        },
        alreadyOwned: () => false,
        grantPack: c.grantPack,
        ownsPack: c.finishPacksOwned.contains,
        salesEnabled: true,
      );
      await store.init();
      await settle();
      final id = finishPacks.keys.first, other = finishPacks.keys.last;
      expect(store.prices[id], '£2.49');
      expect(store.price, '£2.49');
      await store.buyPack(id);
      await store.buyPack(other);
      expect(gateway.calls.where((s) => s.startsWith('buy:')), ['buy:$id']);
      gateway.emit(
        StorePurchaseStatus.pending,
        productId: id,
        needsCompletion: false,
      );
      await settle();
      expect(c.finishPacksOwned, isEmpty);
      gateway.emit(
        StorePurchaseStatus.canceled,
        productId: id,
        needsCompletion: false,
      );
      await settle();
      expect(store.pendingPacks, isEmpty);
      expect(c.finishPacksOwned, isEmpty);
      await store.buyPack(id);
      gateway.emit(StorePurchaseStatus.purchased, productId: id);
      await settle(() => gateway.completed.length == 1);
      expect(c.finishPacksOwned, {id});
      expect(c.meta.forgeUnlocked, false);
      await c.wearFinish(finishPacks[other]!.skins.first);
      expect(c.finish, isNull);
      await c.wearFinish(finishPacks[id]!.skins.first);
      final loaded = GameController(saveDirOverride: dir.path);
      await loaded.loadFinishes();
      expect(loaded.activeRunSkin, finishPacks[id]!.skins.first);
      await store.restorePacks();
      gateway.emit(StorePurchaseStatus.restored, productId: other);
      await settle(() => gateway.completed.length == 2);
      expect(c.finishPacksOwned, {id, other});
      expect(gateway.completed.length, 2);
      await store.buy();
      expect(gateway.calls.last, 'buy:$forgeProductId');
      await store.dispose();
    },
  );
}
