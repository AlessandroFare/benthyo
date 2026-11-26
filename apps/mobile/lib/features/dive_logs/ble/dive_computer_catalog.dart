/// Which dive computers Benthyo can read, and how.
///
/// The in-app BLE path is a handful of manufacturer GATT families that have
/// been implemented (Shearwater, Suunto, Garmin). Everything else — most of
/// the market — reaches the logbook through a UDDF or CSV export from the
/// maker's own app. Keeping both in one catalogue means the app can tell a
/// diver what to do with the computer actually in their hand instead of
/// "unsupported".
library;

/// How a computer's dives reach Benthyo.
enum ComputerPath {
  /// Paired over BLE and read in the app.
  inApp,

  /// The maker's app exports UDDF (Subsurface, MacDive, Divelogs.de all read it).
  uddf,

  /// The maker's app exports a delimited CSV.
  csv,
}

extension ComputerPathX on ComputerPath {
  String get label => switch (this) {
        ComputerPath.inApp => 'In app',
        ComputerPath.uddf => 'UDDF',
        ComputerPath.csv => 'CSV',
      };

  String get hint => switch (this) {
        ComputerPath.inApp => 'Pair over Bluetooth and sync in Benthyo',
        ComputerPath.uddf =>
          'Export UDDF from the maker\'s app, then Import dives',
        ComputerPath.csv => 'Export CSV from the maker\'s app, then Import dives',
      };
}

/// One brand-and-route group: a brand's models that all reach the logbook the
/// same way. A brand can appear more than once (Suunto's BLE watches beside its
/// USB/IR computers).
class DiveComputerGroup {
  const DiveComputerGroup(this.brand, this.path, this.models);

  final String brand;
  final ComputerPath path;
  final List<String> models;

  /// Tokens a BLE advertising name could match, longest first so "Descent Mk2i"
  /// wins over "Mk2".
  List<String> get tokens {
    final out = <String>{};
    for (final model in models) {
      final whole = _normalize(model);
      if (whole.length >= 3) out.add(whole);
      for (final word in model.split(' ')) {
        final token = _normalize(word);
        if (token.length >= 3) out.add(token);
      }
    }
    final byLength = out.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    return byLength;
  }
}

String _normalize(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

/// Every computer the app knows about, by brand.
const diveComputerGroups = <DiveComputerGroup>[
  DiveComputerGroup('Shearwater', ComputerPath.inApp, [
    'Perdix 2',
    'Perdix AI',
    'Perdix',
    'Petrel 3',
    'Petrel 2',
    'Petrel',
    'Peregrine',
    'Teric',
    'Nerd 2',
    'Nerd',
    'Predator',
    'Tern',
    'Xen',
  ]),
  DiveComputerGroup('Suunto', ComputerPath.inApp, [
    'D5',
    'EON Steel',
    'EON Core',
  ]),
  DiveComputerGroup('Suunto', ComputerPath.uddf, [
    'D4',
    'D4i',
    'D6',
    'D6i',
    'D9',
    'DX',
    'Zoop',
    'Vyper',
    'Vyper Air',
    'Cobra',
    'Cobra3',
    'Gekko',
    'Mosquito',
    'HelO2',
    'Stinger',
    'Solution',
    'Spyder',
    'Ocean',
  ]),
  DiveComputerGroup('Garmin', ComputerPath.inApp, [
    'Descent Mk1',
    'Descent Mk2',
    'Descent Mk2i',
    'Descent Mk2s',
    'Descent Mk3',
    'Descent Mk3i',
    'Descent G1',
    'Descent G2',
    'Descent T1',
    'Descent T2',
    'Descent X50',
  ]),
  DiveComputerGroup('Scubapro', ComputerPath.uddf, [
    'Galileo',
    'G2',
    'G3',
    'Aladin',
    'Luna',
    'Luna 2',
    'Mantis',
    'Mantis 2',
    'Nova',
    'Chromis',
  ]),
  DiveComputerGroup('Mares', ComputerPath.uddf, [
    'Genius',
    'Quad',
    'Quad Air',
    'Puck',
    'Puck Pro',
    'Smart',
    'Nemo',
    'Nemo Wide',
    'Horizon',
    'Sirius',
    'Matrix',
    'Blizzard',
  ]),
  DiveComputerGroup('Cressi', ComputerPath.uddf, [
    'Giotto',
    'Leonardo',
    'Goa',
    'Cartesio',
    'Michelangelo',
    'Neon',
    'Newton',
    'Drake',
    'Donatello',
  ]),
  DiveComputerGroup('Aqualung', ComputerPath.uddf, [
    'i330R',
    'i470TC',
    'i750TC',
    'i770R',
    'i300C',
    'i200C',
  ]),
  DiveComputerGroup('Oceanic', ComputerPath.uddf, [
    'Geo',
    'Geo 2',
    'Veo',
    'Veo 4',
    'OCi',
    'Pro Plus',
    'Atom',
    'VTX',
    'DataMask',
    'B.U.D.',
  ]),
  DiveComputerGroup('Sherwood', ComputerPath.uddf, [
    'Amphos',
    'Insight',
    'Wisdom',
  ]),
  DiveComputerGroup('Genesis', ComputerPath.uddf, [
    'React',
    'Centauri',
    'Resource',
  ]),
  DiveComputerGroup('Hollis', ComputerPath.uddf, [
    'DG01',
    'DG02',
    'TX1',
  ]),
  DiveComputerGroup('Tusa', ComputerPath.uddf, [
    'IQ-1200',
    'Zen',
    'Visio',
  ]),
  DiveComputerGroup('Deepblu', ComputerPath.uddf, [
    'Cosmiq',
    'Cosmiq+',
  ]),
  DiveComputerGroup('Ratio', ComputerPath.uddf, [
    'iX3M',
    'iDive',
    'iX2',
  ]),
  DiveComputerGroup('Heinrichs Weikamp', ComputerPath.uddf, [
    'OSTC 2',
    'OSTC 3',
    'OSTC 4',
    'OSTC Plus',
    'OSTC Sport',
  ]),
  DiveComputerGroup('Divesoft', ComputerPath.uddf, [
    'Freedom',
    'Liberty',
  ]),
  DiveComputerGroup('Liquivision', ComputerPath.uddf, [
    'Lynx',
    'Xen',
    'Kaon',
    'X1',
  ]),
  DiveComputerGroup('Atomic Aquatics', ComputerPath.uddf, [
    'Cobalt',
    'Cobalt 2',
  ]),
  DiveComputerGroup('Zeagle', ComputerPath.uddf, [
    'N1',
    'N2',
  ]),
  DiveComputerGroup('Seac', ComputerPath.uddf, [
    'Guru',
    'Jack',
    'Screen',
    'Action',
    'Partner',
  ]),
  DiveComputerGroup('XDeep', ComputerPath.uddf, [
    'Zen',
    'NX',
    'Black',
  ]),
  DiveComputerGroup('Beuchat', ComputerPath.uddf, [
    'Mundial',
    'Voyager',
  ]),
  DiveComputerGroup('Poseidon', ComputerPath.uddf, [
    'MkVI',
    'Cyklon',
  ]),
  DiveComputerGroup('Halcyon', ComputerPath.uddf, [
    'Symbios',
  ]),
];

/// A recognised computer from a BLE advertising name.
class DiveComputerMatch {
  const DiveComputerMatch({
    required this.brand,
    required this.model,
    required this.path,
  });

  final String brand;

  /// Null when only the brand came through in the advertised name.
  final String? model;
  final ComputerPath path;

  String get label => model == null ? brand : '$brand $model';
}

/// Matches a BLE name ("Perdix 2", "Suunto D5", "Garmin Descent Mk2i") against
/// the catalogue. Null when nothing in the name is recognised.
DiveComputerMatch? matchDiveComputer(String bleName) {
  final name = _normalize(bleName);
  if (name.isEmpty) return null;

  // A brand in the name is the strongest signal: "oceanic" contains "ocean",
  // which is a Suunto model, so tokens alone would pick the wrong brand.
  DiveComputerGroup? brandGroup;
  var brandLength = 0;
  for (final group in diveComputerGroups) {
    final brand = _normalize(group.brand);
    if (brand.length > brandLength && name.contains(brand)) {
      brandGroup = group;
      brandLength = brand.length;
    }
  }

  if (brandGroup != null) {
    return _matchModel(name, brand: brandGroup.brand) ??
        DiveComputerMatch(
          brand: brandGroup.brand,
          model: null,
          path: brandGroup.path,
        );
  }

  // No brand in the name: a bare model ("Perdix 2", "Descent Mk2i").
  return _matchModel(name);
}

/// The longest model of [brand] (or of any brand) found in [name].
DiveComputerMatch? _matchModel(String name, {String? brand}) {
  DiveComputerMatch? best;
  var bestLength = 0;
  for (final group in diveComputerGroups) {
    if (brand != null && group.brand != brand) continue;
    for (final model in group.models) {
      final token = _normalize(model);
      if (token.length > bestLength && name.contains(token)) {
        best = DiveComputerMatch(
          brand: group.brand,
          model: model,
          path: group.path,
        );
        bestLength = token.length;
      }
    }
  }
  return best;
}

/// How many individual models the catalogue covers. The UI reads this instead
/// of hardcoding a number, so the claim cannot drift from the data.
int get supportedDiveComputerCount => diveComputerGroups.fold(
      0,
      (sum, group) => sum + group.models.length,
    );