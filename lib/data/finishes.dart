import 'skins.dart';

/// Checkout remains disabled even if a product is present on a storefront.
const finishSales = bool.fromEnvironment('EMBER_FINISH_SALES');
const finishPacks = <String, ({String name, List<String> skins})>{
  'emberdelve_moonwell': (name: 'Moonwell', skins: ['moonpool', 'iris_ice']),
  'emberdelve_dragonheart': (
    name: 'Dragonheart',
    skins: ['sunscale', 'rosefire'],
  ),
};

// Separate catalog: these IDs cannot be redeemed with Embers.
const finishes = <String, DieSkinDef>{
  'moonpool': DieSkinDef(
    'moonpool',
    'Tidal Glass',
    '',
    costEmbers: 0,
    bodyArgb: 0xff71ffe9,
    inkArgb: 0xff052635,
  ),
  'iris_ice': DieSkinDef(
    'iris_ice',
    'Iris Ice',
    '',
    costEmbers: 0,
    bodyArgb: 0xffc2a7ff,
    inkArgb: 0xff250949,
  ),
  'sunscale': DieSkinDef(
    'sunscale',
    'Sunscale',
    '',
    costEmbers: 0,
    bodyArgb: 0xffffb339,
    inkArgb: 0xff301107,
  ),
  'rosefire': DieSkinDef(
    'rosefire',
    'Rosefire',
    '',
    costEmbers: 0,
    bodyArgb: 0xffff839c,
    inkArgb: 0xff34051e,
  ),
};
