import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../../core/settings/units.dart';

/// Live ocean surface current sample (Open-Meteo Marine / Copernicus SMOC).
class MarineCurrentSample {
  const MarineCurrentSample({
    required this.point,
    required this.velocityKmh,
    required this.directionDeg,
    this.observedAt,
  });

  final LatLng point;
  final double velocityKmh;
  final double directionDeg;

  /// Model run time reported by Open-Meteo. Null when the API omits it.
  final DateTime? observedAt;

  bool get isSignificant => velocityKmh >= 0.3;
}

/// Point sea state from Open-Meteo Marine + Forecast. Free, no API key.
class SeaConditions {  const SeaConditions({
    this.waveHeightM,
    this.seaTemperatureC,
    this.windSpeedKmh,
    this.windDirectionDeg,
    this.observedAt,
  });

  final double? waveHeightM;
  final double? seaTemperatureC;
  final double? windSpeedKmh;
  final double? windDirectionDeg;
  final DateTime? observedAt;

  bool get isEmpty =>
      waveHeightM == null && seaTemperatureC == null && windSpeedKmh == null;
}

class MarineBounds {
  const MarineBounds({
    required this.south,
    required this.north,
    required this.west,
    required this.east,
  });

  final double south;
  final double north;
  final double west;
  final double east;

  /// Snap a viewport to a half-degree grid. Panning a few hundred metres must
  /// not create a new provider family key and a new network request.
  factory MarineBounds.rounded({
    required double south,
    required double north,
    required double west,
    required double east,
  }) {
    double snap(double value) => (value * 2).roundToDouble() / 2;
    return MarineBounds(
      south: snap(south).clamp(-85.0, 85.0),
      north: snap(north).clamp(-85.0, 85.0),
      west: snap(west).clamp(-180.0, 180.0),
      east: snap(east).clamp(-180.0, 180.0),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MarineBounds &&
      other.south == south &&
      other.north == north &&
      other.west == west &&
      other.east == east;

  @override
  int get hashCode => Object.hash(south, north, west, east);
}

/// What the sea is doing on a departure's date, at the site. One line the
/// diver and the centre read the same way: can the boat go?
class DepartureSea {
  const DepartureSea({
    required this.date,
    this.maxWaveM,
    this.maxWindKmh,
  });

  final DateTime date;
  final double? maxWaveM;
  final double? maxWindKmh;

  bool get isEmpty => maxWaveM == null && maxWindKmh == null;

  /// Null when the date is outside the forecast horizon.
  String? get verdict {
    if (isEmpty) return null;
    final wave = maxWaveM ?? 0;
    final wind = maxWindKmh ?? 0;
    if (wave >= 1.2 || wind >= 40) return 'rough';
    if (wave >= 0.6 || wind >= 25) return 'choppy';
    return 'good';
  }
}

class MarineCurrentsService {
  MarineCurrentsService({http.Client? client})
      : _http = client ?? http.Client();

  final http.Client _http;
  static const _base = 'https://marine-api.open-meteo.com/v1/marine';

  /// Fetch a coarse grid of current vectors inside [bounds] (max 36 points).
  Future<List<MarineCurrentSample>> fetchGrid(MarineBounds bounds) async {
    final points = _gridPoints(bounds, gridSize: 6);
    if (points.isEmpty) return const [];

    final lats = points.map((p) => p.latitude.toStringAsFixed(2)).join(',');
    final lngs = points.map((p) => p.longitude.toStringAsFixed(2)).join(',');

    final uri = Uri.parse(_base).replace(
      queryParameters: {
        'latitude': lats,
        'longitude': lngs,
        'current': 'ocean_current_velocity,ocean_current_direction',
        'cell_selection': 'sea',
      },
    );

    final res = await _http.get(uri);
    if (res.statusCode >= 400) {
      throw Exception('Marine API ${res.statusCode}');
    }

    final decoded = jsonDecode(res.body);
    if (decoded is List) {
      return decoded
          .whereType<Map<String, dynamic>>()
          .expand((block) => _parseSingle(block))
          .where((s) => s.isSignificant)
          .toList();
    }

    final body = decoded as Map<String, dynamic>;
    return _parseSingle(body).where((s) => s.isSignificant).toList();
  }

  List<MarineCurrentSample> _parseSingle(Map<String, dynamic> body) {
    if (body.containsKey('current')) {
      final current = body['current'] as Map<String, dynamic>;
      final velocity = (current['ocean_current_velocity'] as num?)?.toDouble();
      final direction =
          (current['ocean_current_direction'] as num?)?.toDouble();
      final lat = (body['latitude'] as num?)?.toDouble();
      final lng = (body['longitude'] as num?)?.toDouble();
      if (velocity != null && direction != null && lat != null && lng != null) {
        return [
          MarineCurrentSample(
            point: LatLng(lat, lng),
            velocityKmh: velocity,
            directionDeg: direction,
            observedAt: DateTime.tryParse(current['time']?.toString() ?? ''),
          ),
        ];
      }
    }
    return const [];
  }

  Future<MarineCurrentSample?> fetchPoint(LatLng point) async {
    final uri = Uri.parse(_base).replace(
      queryParameters: {
        'latitude': point.latitude.toStringAsFixed(4),
        'longitude': point.longitude.toStringAsFixed(4),
        'current': 'ocean_current_velocity,ocean_current_direction',
        'cell_selection': 'sea',
      },
    );
    final res = await _http.get(uri);
    if (res.statusCode >= 400) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final current = body['current'] as Map<String, dynamic>?;
    if (current == null) return null;
    final velocity = (current['ocean_current_velocity'] as num?)?.toDouble();
    final direction = (current['ocean_current_direction'] as num?)?.toDouble();
    if (velocity == null || direction == null) return null;
    return MarineCurrentSample(
      point: point,
      velocityKmh: velocity,
      directionDeg: direction,
      observedAt: DateTime.tryParse(current['time']?.toString() ?? ''),
    );
  }

  /// Sea surface temperature, wave height, and wind for a site. Two free
  /// Open-Meteo calls; any failed half is simply omitted.
  Future<SeaConditions> fetchSeaConditions(LatLng point) async {
    final lat = point.latitude.toStringAsFixed(3);
    final lng = point.longitude.toStringAsFixed(3);

    final marineUri = Uri.parse(_base).replace(
      queryParameters: {
        'latitude': lat,
        'longitude': lng,
        'current': 'wave_height,sea_surface_temperature',
        'cell_selection': 'sea',
      },
    );
    final windUri = Uri.parse('https://api.open-meteo.com/v1/forecast').replace(
      queryParameters: {
        'latitude': lat,
        'longitude': lng,
        'current': 'wind_speed_10m,wind_direction_10m',
        'wind_speed_unit': 'kmh',
      },
    );

    final responses = await Future.wait([
      _http.get(marineUri),
      _http.get(windUri),
    ]);

    double? marine(String key) {
      if (responses[0].statusCode >= 400) return null;
      try {
        final body = jsonDecode(responses[0].body) as Map<String, dynamic>;
        final current = body['current'] as Map<String, dynamic>?;
        return (current?[key] as num?)?.toDouble();
      } catch (_) {
        return null;
      }
    }

    double? wind(String key) {
      if (responses[1].statusCode >= 400) return null;
      try {
        final body = jsonDecode(responses[1].body) as Map<String, dynamic>;
        final current = body['current'] as Map<String, dynamic>?;
        return (current?[key] as num?)?.toDouble();
      } catch (_) {
        return null;
      }
    }

    DateTime? observedAt;
    try {
      final body = jsonDecode(responses[0].body) as Map<String, dynamic>;
      observedAt = DateTime.tryParse(
        (body['current'] as Map<String, dynamic>?)?['time']?.toString() ?? '',
      );
    } catch (_) {
      // Leave the timestamp out rather than failing the whole card.
    }

    return SeaConditions(
      waveHeightM: marine('wave_height'),
      seaTemperatureC: marine('sea_surface_temperature'),
      windSpeedKmh: wind('wind_speed_10m'),
      windDirectionDeg: wind('wind_direction_10m'),
      observedAt: observedAt,
    );
  }

  /// The sea on a future date at a site. Open-Meteo gives 7 days of marine
  /// hourly data; past that the card simply stays quiet.
  Future<DepartureSea?> fetchDepartureSea(LatLng point, DateTime date) async {
    final day = DateTime(date.year, date.month, date.day);
    final today = DateTime.now();
    final offset = day.difference(DateTime(today.year, today.month, today.day)).inDays;
    if (offset < 0 || offset > 7) return null;

    final lat = point.latitude.toStringAsFixed(3);
    final lng = point.longitude.toStringAsFixed(3);
    final iso = day.toIso8601String().split('T').first;

    final marineUri = Uri.parse(_base).replace(
      queryParameters: {
        'latitude': lat,
        'longitude': lng,
        'hourly': 'wave_height',
        'start_date': iso,
        'end_date': iso,
        'timezone': 'auto',
        'cell_selection': 'sea',
      },
    );
    final windUri = Uri.parse('https://api.open-meteo.com/v1/forecast').replace(
      queryParameters: {
        'latitude': lat,
        'longitude': lng,
        'hourly': 'wind_speed_10m',
        'wind_speed_unit': 'kmh',
        'start_date': iso,
        'end_date': iso,
        'timezone': 'auto',
      },
    );

    final responses =
        await Future.wait([_http.get(marineUri), _http.get(windUri)]);

    double? peak(http.Response res, String key) {
      if (res.statusCode >= 400) return null;
      try {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final values = (body['hourly'] as Map<String, dynamic>?)?[key] as List?;
        if (values == null) return null;
        double? top;
        for (final value in values) {
          final n = (value as num?)?.toDouble();
          if (n != null && (top == null || n > top)) top = n;
        }
        return top;
      } catch (_) {
        return null;
      }
    }

    final sea = DepartureSea(
      date: day,
      maxWaveM: peak(responses[0], 'wave_height'),
      maxWindKmh: peak(responses[1], 'wind_speed_10m'),
    );
    return sea.isEmpty ? null : sea;
  }

  List<LatLng> _gridPoints(MarineBounds bounds, {required int gridSize}) {
    final latStep = (bounds.north - bounds.south) / (gridSize - 1);
    final lngStep = (bounds.east - bounds.west) / (gridSize - 1);
    if (latStep.abs() < 0.01 || lngStep.abs() < 0.01) {
      return [
        LatLng(
            (bounds.north + bounds.south) / 2, (bounds.east + bounds.west) / 2,),
      ];
    }

    final points = <LatLng>[];
    for (var i = 0; i < gridSize; i++) {
      for (var j = 0; j < gridSize; j++) {
        points
            .add(LatLng(bounds.south + latStep * i, bounds.west + lngStep * j));
      }
    }
    return points;
  }

  void dispose() => _http.close();
}

/// Drift-planning hint from bathymetry profile + currents.
class DriftPlanHint {
  const DriftPlanHint({
    required this.label,
    required this.detail,
    required this.level,
  });

  final String label;
  final String detail;
  final DriftRiskLevel level;

  static DriftPlanHint compute({
    required double depthMin,
    required double depthMax,
    required String siteType,
    required Units units,
    MarineCurrentSample? liveCurrent,
    double? loggedVisibilityM,
  }) {
    final drop = depthMax - depthMin;
    final steep = drop >= 15 || depthMax >= 30;
    final wallLike = siteType == 'wall' || siteType == 'pinnacle';
    final liveKmh = liveCurrent?.velocityKmh ?? 0;
    final strongLive = liveKmh >= 1.5;
    final moderateLive = liveKmh >= 0.6;
    final liveLabel = units.speedKmh(liveKmh);

    if ((steep || wallLike) && strongLive) {
      return DriftPlanHint(
        label: 'Drift dive likely',
        detail:
            'Steep profile (${units.depthRange(depthMin, depthMax)}) with live current ~$liveLabel. Plan boat cover.',
        level: DriftRiskLevel.high,
      );
    }
    if (wallLike && moderateLive) {
      return DriftPlanHint(
        label: 'Along-wall drift',
        detail:
            'Moderate live current ($liveLabel). Use slope as reference; note exit point.',
        level: DriftRiskLevel.moderate,
      );
    }
    if (steep && drop > 25) {
      return DriftPlanHint(
        label: 'Vertical profile',
        detail:
            'Large depth range — check isolines for slope; ${loggedVisibilityM != null ? 'typical vis ${units.depth(loggedVisibilityM)}' : 'log visibility after dive'}.',
        level: DriftRiskLevel.moderate,
      );
    }
    if (liveKmh > 0 && liveKmh < 0.6) {
      return DriftPlanHint(
        label: 'Mostly sheltered',
        detail:
            'Light live current ($liveLabel). Good for training or photography.',
        level: DriftRiskLevel.low,
      );
    }
    return const DriftPlanHint(
      label: 'Calm surface',
      detail: 'Check the bottom profile before entry.',
      level: DriftRiskLevel.low,
    );
  }
}

enum DriftRiskLevel { low, moderate, high }

double directionToRadians(double directionDeg) =>
    (directionDeg - 90) * math.pi / 180;
