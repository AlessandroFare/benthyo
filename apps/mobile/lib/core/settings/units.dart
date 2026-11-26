import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Diver-facing measurement system. Values are always stored in metric; this
/// only changes what the UI shows and which numbers the pickers offer.
enum UnitSystem { metric, imperial }

class UnitSystemNotifier extends StateNotifier<UnitSystem> {
  UnitSystemNotifier() : super(UnitSystem.metric) {
    _load();
  }

  static const _prefKey = 'unit_system';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_prefKey) == UnitSystem.imperial.name) {
      state = UnitSystem.imperial;
    }
  }

  Future<void> select(UnitSystem system) async {
    state = system;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, system.name);
  }
}

final unitSystemProvider =
    StateNotifierProvider<UnitSystemNotifier, UnitSystem>(
  (ref) => UnitSystemNotifier(),
);

/// Formats stored metric values for the selected system and converts picker
/// values between display units and metric.
class Units {
  const Units(this.system);

  final UnitSystem system;

  bool get isMetric => system == UnitSystem.metric;

  static const _feetPerMetre = 3.28084;
  static const _psiPerBar = 14.5038;
  static const _poundsPerKg = 2.20462;
  static const _milesPerKm = 0.621371;
  static const _cuFtPerLitre = 0.0353147;
  static const _litresPerCuFt = 28.3168;
  // Imperial tank sizes are nominal gas capacity at 200 bar, the convention
  // divers use ("AL80"), not the water volume in cubic feet.
  static const _nominalBar = 200.0;

  String get depthUnit => isMetric ? 'm' : 'ft';

  String _depthNumber(double metres, int decimals) => isMetric
      ? metres.toStringAsFixed(decimals)
      : (metres * _feetPerMetre).toStringAsFixed(decimals);

  String depth(double metres, {int decimals = 0}) =>
      '${_depthNumber(metres, decimals)} $depthUnit';

  /// A 0 minimum means "unknown" (the ETL writes 0, not null), so a site with
  /// no reported entry depth reads "30 m", never "0–30 m".
  String depthRange(double minM, double maxM) => minM > 0
      ? '${_depthNumber(minM, 0)}–${_depthNumber(maxM, 0)} $depthUnit'
      : depth(maxM);

  String distanceKm(double km) {
    if (isMetric) {
      return km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1)} km';
    }
    final miles = km * _milesPerKm;
    return miles < 0.1 ? '0.1 mi' : '${miles.toStringAsFixed(1)} mi';
  }

  String temperature(double celsius) => isMetric
      ? '${celsius.round()} °C'
      : '${(celsius * 9 / 5 + 32).round()} °F';

  String pressure(double bar) => isMetric
      ? '${bar.round()} bar'
      : '${(bar * _psiPerBar).round()} psi';

  String volume(double litres) => isMetric
      ? '${litres.toStringAsFixed(litres == litres.roundToDouble() ? 0 : 1)} L'
      : '${(litres * _nominalBar / _litresPerCuFt).round()} cu ft';

  String sac(double litresPerMin) => isMetric
      ? '${litresPerMin.toStringAsFixed(1)} L/min'
      : '${(litresPerMin * _cuFtPerLitre).toStringAsFixed(2)} cu ft/min';

  String waveHeight(double metres) => isMetric
      ? '${metres.toStringAsFixed(1)} m'
      : '${(metres * _feetPerMetre).toStringAsFixed(1)} ft';

  String weight(double kilograms) => isMetric
      ? '${kilograms.toStringAsFixed(kilograms == kilograms.roundToDouble() ? 0 : 1)} kg'
      : '${(kilograms * _poundsPerKg).round()} lb';

  String speedKmh(double kmh) => isMetric
      ? '${kmh.round()} km/h'
      : '${(kmh * _milesPerKm).round()} mph';

  String scaleBar(double metres) {
    if (isMetric) {
      return metres >= 1000
          ? '${(metres / 1000).toStringAsFixed(metres >= 10000 ? 0 : 1)} km'
          : '${metres.round()} m';
    }
    final feet = metres * _feetPerMetre;
    return feet >= 5280
        ? '${(feet / 5280).toStringAsFixed(feet >= 52800 ? 0 : 1)} mi'
        : '${feet.round()} ft';
  }

  // ── Picker conversions: display value ↔ stored metric value ──

  int displayDepth(double metres) =>
      isMetric ? metres.round() : (metres * _feetPerMetre).round();

  double depthFromDisplay(num value) =>
      isMetric ? value.toDouble() : value / _feetPerMetre;

  int displayPressure(double bar) =>
      isMetric ? bar.round() : (bar * _psiPerBar).round();

  double pressureFromDisplay(num value) =>
      isMetric ? value.toDouble() : value / _psiPerBar;

  int displayTemperature(double celsius) =>
      isMetric ? celsius.round() : (celsius * 9 / 5 + 32).round();

  double temperatureFromDisplay(num value) =>
      isMetric ? value.toDouble() : (value - 32) * 5 / 9;

  double displayTank(double litres) => isMetric
      ? litres
      : (litres * _nominalBar / _litresPerCuFt).roundToDouble();

  double tankFromDisplay(num value) =>
      isMetric ? value.toDouble() : value * _litresPerCuFt / _nominalBar;

  int displayWeight(double kilograms) =>
      isMetric ? kilograms.round() : (kilograms * _poundsPerKg).round();

  double weightFromDisplay(num value) =>
      isMetric ? value.toDouble() : value / _poundsPerKg;
}

final unitsProvider = Provider<Units>(
  (ref) => Units(ref.watch(unitSystemProvider)),
);
