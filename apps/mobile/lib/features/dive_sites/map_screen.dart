import 'dart:async' show Timer, unawaited;
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/map_config.dart';
import '../../core/map/dive_map_tile_cache.dart';
import '../../core/models/dive_site.dart';
import '../../core/models/dive_site_filters.dart';
import '../../core/models/enums.dart';
import '../../core/models/nearby_site.dart';
import '../../core/models/species.dart';
import '../../core/settings/units.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/country_names.dart';
import '../../core/widgets/main_navigation.dart';
import 'dive_sites_providers.dart';
import 'map_explore_providers.dart';
import '../species/species_providers.dart';
import 'services/marine_currents_service.dart';
import 'widgets/dive_map_layers.dart';
import 'widgets/map_filter_sheet.dart';
import 'widgets/map_layer_sheet.dart';
import 'widgets/map_overlay_layers.dart';
import 'widgets/marker_cluster_layer.dart';
import 'widgets/site_preview_sheet.dart';
import 'widgets/species_picker_sheet.dart';

const _prefBasemap = 'dive_map_basemap';
const _prefContours = 'dive_map_contours';
const _prefSeamarks = 'dive_map_seamarks';
const _prefLiveCurrents = 'dive_map_live_currents';
const _prefSpeciesHeatmap = 'dive_map_species_heatmap';
const _prefOfflineCache = 'dive_map_offline_cache';
const _prefHeatmapSpeciesId = 'dive_map_heatmap_species_id';
const _prefRecentSearches = 'dive_map_recent_searches';

// Ink stamp used by the map error and empty states.
const _glassColor = Color(0xF207242F);

/// The chart is a Mercator world map; below this the world is narrower than
/// the screen and the tiles read as a small island in a grey sea.
const _minZoom = 2.0;
const _maxZoom = 18.0;

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final _mapController = MapController();
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _searchDebounce;
  Timer? _boundsDebounce;
  Timer? _pointsDebounce;
  List<DiveSiteMapPoint> _points = const [];
  int _total = 0;
  bool _pointsLoading = false;
  Object? _pointsError;

  /// The camera the current points answer, so a pan or zoom can tell whether
  /// what is on screen is still in the loaded viewport.
  int? _fetchedZoom;
  LatLng? _fetchedCenter;
  double _fetchedLatSpan = 0;

  /// Requests overtake each other during a fast pinch: only the newest answer
  /// may replace what is on screen, or a coarse zoom lands on a closer view.
  int _pointsSeq = 0;
  String _query = '';
  List<String> _recentSearches = const [];
  DiveSite? _selectedSite;
  DiveMapBasemap _basemap = DiveMapBasemap.standard;
  bool _showContours = true;
  bool _showSeamarks = true;
  bool _showLiveCurrents = true;
  bool _showSpeciesHeatmap = false;
  bool _offlineCache = true;
  bool _mapReady = false;
  bool _locating = false;
  LatLng? _userLocation;
  String _cacheStats = '';
  Species? _heatmapSpecies;
  MarineBounds _marineBounds = const MarineBounds(
    south: 35,
    north: 46,
    west: 6,
    east: 20,
  );

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(diveSiteFiltersProvider).query;
    _query = initialQuery;
    _searchController.text = initialQuery;
    _loadLayerPrefs();
    _loadRecentSearches();
    _searchController.addListener(_onSearchChanged);
    _searchFocus.addListener(_onSearchFocusChanged);
  }

  void _onSearchFocusChanged() => setState(() {});

  Future<void> _loadRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_prefRecentSearches) ?? const [];
    if (mounted) setState(() => _recentSearches = saved);
  }

  /// Newest first, case-insensitive, capped at five.
  Future<void> _recordSearch(String term) async {
    final trimmed = term.trim();
    if (trimmed.isEmpty) return;
    final next = [
      trimmed,
      ..._recentSearches.where(
        (t) => t.toLowerCase() != trimmed.toLowerCase(),
      ),
    ].take(5).toList();
    setState(() => _recentSearches = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefRecentSearches, next);
  }

  Future<void> _clearRecentSearches() async {
    setState(() => _recentSearches = const []);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefRecentSearches);
  }

  /// Runs a suggestion: fills the field (the debounce turns it into a
  /// filter), remembers it and closes the panel so the chart is visible.
  void _applySearch(String term) {
    _searchController.text = term;
    _searchController.selection = TextSelection.collapsed(
      offset: term.length,
    );
    unawaited(_recordSearch(term));
    _searchFocus.unfocus();
  }

  /// 300 ms debounce: one query per pause, not one per keystroke.
  void _onSearchChanged() {
    final q = _searchController.text.trim();
    if (q == _query) return;
    setState(() => _query = q);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      final filters = ref.read(diveSiteFiltersProvider);
      ref.read(diveSiteFiltersProvider.notifier).state = q.isEmpty
          ? filters.copyWith(clearQuery: true)
          : filters.copyWith(query: q);
    });
  }

  Future<void> _loadLayerPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    setState(() {
      final saved = prefs.getString(_prefBasemap);
      _basemap =
          DiveMapBasemap.values.asNameMap()[saved] ?? DiveMapBasemap.standard;
      _showContours = prefs.getBool(_prefContours) ?? !kIsWeb;
      _showSeamarks = prefs.getBool(_prefSeamarks) ?? true;
      _showLiveCurrents = prefs.getBool(_prefLiveCurrents) ?? true;
      _showSpeciesHeatmap = prefs.getBool(_prefSpeciesHeatmap) ?? false;
      _offlineCache = prefs.getBool(_prefOfflineCache) ?? true;
    });

    // The map is already on screen; species and cache stats arrive after it.
    unawaited(_loadHeatmapSpecies(prefs));
    unawaited(_refreshCacheStats());
  }

  Future<void> _loadHeatmapSpecies(SharedPreferences prefs) async {
    final speciesId = prefs.getString(_prefHeatmapSpeciesId);
    if (speciesId == null) return;
    try {
      final species =
          await ref.read(speciesRepositoryProvider).fetchById(speciesId);
      if (mounted) setState(() => _heatmapSpecies = species);
    } catch (_) {
      // Offline: keep the heatmap off instead of blocking the map.
    }
  }

  Future<void> _refreshCacheStats() async {
    final stats = await DiveMapTileCache.cacheStats();
    if (mounted) setState(() => _cacheStats = stats);
  }

  Future<void> _persistLayerPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefBasemap, _basemap.name);
    await prefs.setBool(_prefContours, _showContours);
    await prefs.setBool(_prefSeamarks, _showSeamarks);
    await prefs.setBool(_prefLiveCurrents, _showLiveCurrents);
    await prefs.setBool(_prefSpeciesHeatmap, _showSpeciesHeatmap);
    await prefs.setBool(_prefOfflineCache, _offlineCache);
    if (_heatmapSpecies != null) {
      await prefs.setString(_prefHeatmapSpeciesId, _heatmapSpecies!.id);
    }
    unawaited(_refreshCacheStats());
  }

  /// Updates the zoom badge live and refetches currents only after the camera
  /// settles. Bounds are snapped to a half-degree grid so a small pan does not
  /// create a new provider key.
  void _updateMarineBounds({bool immediate = false}) {
    if (!_mapReady) return;
    final camera = _mapController.camera;
    final bounds = camera.visibleBounds;
    ref.read(mapViewStateProvider.notifier).state =
        MapViewState(center: camera.center, zoom: camera.zoom);
    _boundsDebounce?.cancel();
    if (immediate) {
      _applyMarineBounds(bounds);
    } else {
      _boundsDebounce = Timer(
        const Duration(milliseconds: 450),
        () => _applyMarineBounds(bounds),
      );
    }
  }

  void _applyMarineBounds(LatLngBounds bounds) {
    if (!mounted) return;
    final rounded = MarineBounds.rounded(
      south: bounds.south,
      north: bounds.north,
      west: bounds.west,
      east: bounds.east,
    );
    if (rounded == _marineBounds) return;
    setState(() => _marineBounds = rounded);
  }

  /// A marker carries only the point's four fields; the preview sheet needs
  /// the whole site, so fetch it by id before showing the panel.
  Future<void> _selectPoint(DiveSiteMapPoint point) async {
    final id = point.id;
    if (id == null) return;
    final site = await ref.read(diveSiteProvider(id).future);
    if (!mounted || site == null) return;
    _selectSite(site);
  }

  /// True when the chart has moved far enough that the loaded points no longer
  /// cover it. The request is padded by half a screen on every side, so a short
  /// pan is already covered.
  bool _pointsStale() {
    if (!_mapReady) return false;
    final camera = _mapController.camera;
    if (_fetchedZoom != camera.zoom.round().clamp(0, 19)) return true;
    final center = _fetchedCenter;
    if (center == null) return true;
    final slack = _fetchedLatSpan * 0.35;
    return (camera.center.latitude - center.latitude).abs() > slack ||
        (camera.center.longitude - center.longitude).abs() > slack;
  }

  void _schedulePointsLoad({bool immediate = false}) {
    _pointsDebounce?.cancel();
    if (immediate) {
      unawaited(_loadPoints());
      return;
    }
    _pointsDebounce = Timer(
      const Duration(milliseconds: 350),
      () => unawaited(_loadPoints()),
    );
  }

  Future<void> _loadPoints() async {
    if (!_mapReady || !mounted) return;
    final seq = ++_pointsSeq;
    final camera = _mapController.camera;
    final bounds = camera.visibleBounds;
    final latSpan = (bounds.north - bounds.south).abs();
    final lngSpan = (bounds.east - bounds.west).abs();
    final zoom = camera.zoom.round().clamp(0, 19);
    // Half a screen of margin each way, so panning does not immediately run
    // off the loaded area.
    final south = (bounds.south - latSpan * 0.5).clamp(-85.0, 85.0);
    final north = (bounds.north + latSpan * 0.5).clamp(-85.0, 85.0);
    setState(() {
      _pointsLoading = true;
      _pointsError = null;
    });
    try {
      final result = await ref.read(diveSitesRepositoryProvider).fetchMapPoints(
            ref.read(diveSiteFiltersProvider),
            zoom: zoom,
            south: south,
            north: north,
            west: bounds.west - lngSpan * 0.5,
            east: bounds.east + lngSpan * 0.5,
          );
      if (!mounted || seq != _pointsSeq) return;
      setState(() {
        _points = result.points;
        _total = result.total;
        _pointsLoading = false;
        _fetchedZoom = zoom;
        _fetchedCenter = camera.center;
        _fetchedLatSpan = latSpan == 0 ? 1 : latSpan;
      });
    } catch (error) {
      if (!mounted || seq != _pointsSeq) return;
      setState(() {
        _pointsLoading = false;
        _pointsError = error;
      });
    }
  }

  void _selectSite(DiveSite site) {
    setState(() => _selectedSite = site);
    if (!_mapReady) return;
    // Keep the marker above the preview sheet instead of behind it.
    final camera = _mapController.camera;
    final latSpan = camera.visibleBounds.north - camera.visibleBounds.south;
    _mapController.move(
      LatLng(site.location.latitude - latSpan * 0.18, site.location.longitude),
      camera.zoom,
    );
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() => _query = '');
    ref.read(diveSiteFiltersProvider.notifier).state = DiveSiteFilters.empty;
  }

  Future<void> _locateMe() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showSnack('Location permission is needed to centre the chart on you.');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() => _userLocation = point);
      if (_mapReady) {
        _mapController.move(point, 11);
        _updateMarineBounds(immediate: true);
      }
    } catch (_) {
      _showSnack('Could not get your location. Check GPS and try again.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// Opens the suggest-a-site form on the spot the diver is looking at, so the
  /// coordinates they meant are already filled in.
  void _suggestSite() {
    final center = _mapReady ? _mapController.camera.center : null;
    final query =
        center == null ? '' : '?lat=${center.latitude}&lng=${center.longitude}';
    context.push('/suggest-site$query');
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _boundsDebounce?.cancel();
    _pointsDebounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _openLayerSheet() async {
    await MapLayerSheet.show(
      context,
      basemap: _basemap,
      showContours: _showContours,
      showSeamarks: _showSeamarks,
      showLiveCurrents: _showLiveCurrents,
      showSpeciesHeatmap: _showSpeciesHeatmap,
      offlineCache: _offlineCache,
      cacheStats: _cacheStats,
      heatmapSpecies: _heatmapSpecies,
      onBasemapChanged: (mode) {
        setState(() => _basemap = mode);
        _persistLayerPrefs();
      },
      onContoursChanged: (value) {
        setState(() => _showContours = value);
        _persistLayerPrefs();
      },
      onSeamarksChanged: (value) {
        setState(() => _showSeamarks = value);
        _persistLayerPrefs();
      },
      onLiveCurrentsChanged: (value) {
        setState(() => _showLiveCurrents = value);
        _persistLayerPrefs();
      },
      onSpeciesHeatmapChanged: (value) {
        setState(() => _showSpeciesHeatmap = value);
        unawaited(_persistLayerPrefs());
      },
      onOfflineCacheChanged: (value) {
        setState(() => _offlineCache = value);
        _persistLayerPrefs();
      },
      onPickSpecies: () async {
        final picked = await SpeciesPickerSheet.pick(context);
        if (picked != null) {
          setState(() {
            _heatmapSpecies = picked;
            _showSpeciesHeatmap = true;
          });
          unawaited(_persistLayerPrefs());
        }
        return picked;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final filters = ref.watch(diveSiteFiltersProvider);
    final savedView = ref.read(mapViewStateProvider);
    // New filters mean new points, even though the camera has not moved. The
    // chart stays as it is until they arrive; it is never gated on a request.
    ref.listen(diveSiteFiltersProvider, (previous, next) {
      if (previous != next) _schedulePointsLoad(immediate: true);
    });
    final online = ref.watch(isOnlineStreamProvider).valueOrNull;
    final units = ref.watch(unitsProvider);
    final distanceKm = _userLocation != null && _selectedSite != null
        ? const Distance().as(
            LengthUnit.Kilometer,
            _userLocation!,
            _selectedSite!.location,
          )
        : null;

    final currentsAsync = _showLiveCurrents
        ? ref.watch(marineCurrentsGridProvider(_marineBounds))
        : const AsyncValue<List<MarineCurrentSample>>.data([]);

    final heatmapAsync = _showSpeciesHeatmap && _heatmapSpecies != null
        ? ref.watch(speciesHeatmapProvider(_heatmapSpecies!.id))
        : const AsyncValue<List<SpeciesHeatmapPoint>>.data([]);

    final tileProvider =
        DiveMapTileCache.cachedProvider(enabled: _offlineCache);

    // Whether any overlay is active (used to tint the layers FAB).
    final anyOverlay = _showContours ||
        _showSeamarks ||
        _showLiveCurrents ||
        _showSpeciesHeatmap;

    // The suggestion panel owns the search until the diver picks a term,
    // so the chip row steps aside while it is open.
    final showSuggestions = _searchFocus.hasFocus && _query.isEmpty;

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      body: Stack(
        children: [
          // ── Map ──────────────────────────────────────────────────────────
          Builder(
            builder: (context) {
              final contourLayer = DiveMapLayers.contours(
                enabled: _showContours,
                tileProvider: tileProvider,
              );
              final seamarkLayer = DiveMapLayers.seamarks(
                enabled: _showSeamarks,
                tileProvider: tileProvider,
              );

              return FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: savedView?.center ?? const LatLng(38.0, 14.0),
                  initialZoom: (savedView?.zoom ?? 6).clamp(_minZoom, _maxZoom),
                  minZoom: _minZoom,
                  maxZoom: _maxZoom,
                  // Stops the chart from wandering off the sheet: past this the
                  // whole world is a small island floating on grey.
                  cameraConstraint: CameraConstraint.containCenter(
                    bounds: LatLngBounds(
                      const LatLng(-85, -180),
                      const LatLng(85, 180),
                    ),
                  ),
                  backgroundColor: const Color(0xFF0C1824),
                  onTap: (_, __) {
                    _searchFocus.unfocus();
                    setState(() => _selectedSite = null);
                  },
                  onMapReady: () {
                    _mapReady = true;
                    _updateMarineBounds(immediate: true);
                    _schedulePointsLoad(immediate: true);
                  },
                  onMapEvent: (event) {
                    if (event is MapEventMoveEnd) _updateMarineBounds();
                  },
                  onPositionChanged: (camera, hasGesture) {
                    if (_pointsStale()) _schedulePointsLoad();
                  },
                ),
                children: [
                  DiveMapLayers.basemap(
                    _basemap,
                    tileProvider: tileProvider,
                  ),
                  if (contourLayer != null) contourLayer,
                  if (seamarkLayer != null) seamarkLayer,
                  currentsAsync.when(
                    data: (samples) => CurrentArrowsLayer(samples: samples),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                  heatmapAsync.when(
                    data: (points) => SpeciesHeatmapLayer(points: points),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                  MarkerClusterLayer(
                    markers: [
                      for (final point in _points)
                        ClusterMarker(
                          id: point.id ?? '',
                          point: point.location,
                          label: point.name,
                          siteType: point.siteType,
                          depthM: point.depthMax?.toDouble(),
                          count: point.count,
                        ),
                    ],
                    selectedId: _selectedSite?.id,
                    onClusterTap: (items) {
                      // A cell the server built has no members on the device:
                      // zooming in is what it asks for.
                      if (items.length == 1 && items.first.count > 1) {
                        _mapController.move(
                          items.first.point,
                          (_mapController.camera.zoom + 2)
                              .clamp(_minZoom, _maxZoom),
                        );
                        _schedulePointsLoad();
                        return;
                      }
                      if (items.length < 2) {
                        final point = _points
                            .where((p) => p.id == items.first.id)
                            .firstOrNull;
                        if (point != null) _selectPoint(point);
                        return;
                      }
                      // Fit the group rather than jumping to a fixed zoom: a
                      // two-site cluster at zoom 10 lands both sites just off
                      // screen, so the chart looks empty after the tap.
                      _mapController.fitCamera(
                        CameraFit.bounds(
                          bounds: LatLngBounds.fromPoints(
                              items.map((m) => m.point).toList()),
                          padding: const EdgeInsets.all(72),
                          maxZoom: 15,
                        ),
                      );
                    },
                    onMarkerTap: (marker) {
                      final point =
                          _points.where((p) => p.id == marker.id).firstOrNull;
                      if (point != null) _selectPoint(point);
                    },
                  ),
                  _ChartScaleBar(units: units),
                  // Plain chart credit line: the RichAttributionWidget adds
                  // the flutter_map logo and an info button that read as
                  // noise on the chart.
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 96, 34),
                      child: Text(
                        [
                          MapConfig.basemap(_basemap).attribution ?? 'Benthyo',
                          [
                            if (_showContours) 'EMODnet isolines',
                            if (_showSeamarks) 'OpenSeaMap',
                            if (_showLiveCurrents) 'Open-Meteo Marine',
                          ].join(' · '),
                        ].where((line) => line.isNotEmpty).join('\n'),
                        maxLines: 2,
                        style: const TextStyle(
                          fontSize: 10,
                          height: 1.4,
                          color: AppColors.chartInk3,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          // ── Loading, empty and error states ──────────────────────────────
          if (_pointsLoading && _total == 0)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (_pointsError != null && _points.isEmpty)
            Center(
              child: _MapMessage(
                icon: Icons.cloud_off_outlined,
                title: 'The chart could not load',
                subtitle: _pointsError.toString(),
                actionLabel: 'Retry',
                onAction: _loadPoints,
              ),
            ),
          if (_pointsError == null && !_pointsLoading && _total == 0)
            Center(
              child: _MapMessage(
                icon: Icons.search_off,
                title: 'No dive sites match',
                subtitle: 'Clear a filter or try a wider search.',
                actionLabel: 'Reset filters',
                onAction: _resetFilters,
              ),
            ),

          // ── Top overlays: search, filters, site types ────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _GlassPanel(
                          child: Row(
                            children: [
                              const SizedBox(width: AppSpacing.md),
                              const Icon(
                                Icons.search,
                                size: 20,
                                color: AppColors.chartInk3,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  focusNode: _searchFocus,
                                  textInputAction: TextInputAction.search,
                                  onSubmitted: _applySearch,
                                  style: const TextStyle(
                                    color: AppColors.chartInk,
                                    fontSize: 15,
                                  ),
                                  cursorColor: AppColors.data,
                                  // Collapsed + no borders: the theme's
                                  // enabledBorder would otherwise draw a pill
                                  // around the hint text on web.
                                  decoration: const InputDecoration(
                                    isCollapsed: true,
                                    filled: false,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    hintText: 'Search sites, places, life',
                                    hintStyle: TextStyle(
                                      color: AppColors.chartInk3,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              if (_query.isNotEmpty)
                                GestureDetector(
                                  onTap: () {
                                    _searchController.clear();
                                    final f = ref.read(diveSiteFiltersProvider);
                                    ref
                                        .read(diveSiteFiltersProvider.notifier)
                                        .state = f.copyWith(clearQuery: true);
                                  },
                                  child: const Padding(
                                    padding: EdgeInsets.all(AppSpacing.sm),
                                    child: Icon(
                                      Icons.close,
                                      size: 18,
                                      color: AppColors.chartInk3,
                                    ),
                                  ),
                                )
                              else
                                const SizedBox(width: AppSpacing.md),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _FilterButton(
                        count: filters.activeCount,
                        onTap: () => MapFilterSheet.show(context, ref),
                      ),
                    ],
                  ),
                  if (showSuggestions)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.sm),
                      child: _SearchSuggestions(
                        origin: _mapReady
                            ? _mapController.camera.center
                            : (savedView?.center ?? const LatLng(38.0, 14.0)),
                        recents: _recentSearches,
                        onPickRecent: _applySearch,
                        onClose: () => _searchFocus.unfocus(),
                        onClearRecents: _clearRecentSearches,
                      ),
                    ),
                  if (!showSuggestions) ...[
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      height: 44,
                      // The row scrolls; fade the right edge so a clipped chip
                      // reads as "more to the right", not as a layout bug.
                      child: ShaderMask(
                        shaderCallback: (rect) => const LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.white,
                            Colors.white,
                            Colors.transparent
                          ],
                          stops: [0.0, 0.92, 1.0],
                        ).createShader(rect),
                        blendMode: BlendMode.dstIn,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.zero,
                          children: [
                            _MapChip(
                              label: 'All $_total',
                              selected: filters.siteType == null,
                              onTap: () {
                                ref
                                        .read(diveSiteFiltersProvider.notifier)
                                        .state =
                                    filters.copyWith(clearSiteType: true);
                              },
                            ),
                            for (final type in SiteType.values) ...[
                              const SizedBox(width: 6),
                              _MapChip(
                                label: type.label,
                                selected: filters.siteType == type,
                                onTap: () {
                                  ref
                                      .read(diveSiteFiltersProvider.notifier)
                                      .state = filters.siteType ==
                                          type
                                      ? filters.copyWith(clearSiteType: true)
                                      : filters.copyWith(siteType: type);
                                },
                              ),
                            ],
                            const SizedBox(width: AppSpacing.xl),
                          ],
                        ),
                      ),
                    ),
                    if (online == false ||
                        filters.countryCode != null ||
                        (_showSpeciesHeatmap && _heatmapSpecies != null))
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            if (online == false)
                              const _MapStatusChip(
                                icon: Icons.cloud_off_outlined,
                                label: 'Offline · cached chart',
                              ),
                            if (filters.countryCode != null)
                              _MapStatusChip(
                                icon: Icons.flag_outlined,
                                label: countryName(filters.countryCode),
                                onTap: () {
                                  ref
                                      .read(diveSiteFiltersProvider.notifier)
                                      .state = filters.copyWith(
                                    clearCountry: true,
                                  );
                                },
                              ),
                            if (_showSpeciesHeatmap && _heatmapSpecies != null)
                              _MapStatusChip(
                                icon: Icons.thermostat_outlined,
                                label:
                                    'Heatmap: ${_heatmapSpecies!.displayName()}',
                              ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),

          // The preview sheet is the focus while a site is selected; the
          // map controls would sit underneath it, so hide them. The same goes
          // for the suggestion panel, which the controls would overlap.
          if (_selectedSite == null && !showSuggestions)
            Positioned(
              right: AppSpacing.md,
              top: MediaQuery.paddingOf(context).top + 124,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MapFab(
                    icon: anyOverlay ? Icons.layers : Icons.layers_outlined,
                    tinted: anyOverlay,
                    onTap: _openLayerSheet,
                    tooltip: 'Map layers',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _MapFab(
                    icon: Icons.my_location,
                    tinted: _userLocation != null,
                    onTap: _locateMe,
                    tooltip: 'Centre on my location',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _MapFab(
                    icon: Icons.add_location_alt_outlined,
                    onTap: _suggestSite,
                    tooltip: 'Suggest a missing site',
                  ),
                ],
              ),
            ),

          // ── Site preview sheet ────────────────────────────────────────────
          if (_selectedSite != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: SitePreviewSheet(
                site: _selectedSite!,
                distanceKm: distanceKm,
                onClose: () => setState(() => _selectedSite = null),
              ),
            ),
        ],
      ),
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/map'),
    );
  }
}

// ── Scale bar ─────────────────────────────────────────────────────────────────

/// A chart scale bar in the diver's units. The package [Scalebar] is metric
/// only, so this picks a round distance that fits the map at the current zoom.
class _ChartScaleBar extends StatelessWidget {
  const _ChartScaleBar({required this.units});

  final Units units;

  static const _metricStops = <double>[
    1,
    2,
    5,
    10,
    20,
    50,
    100,
    200,
    500,
    1000,
    2000,
    5000,
    10000,
    20000,
    50000,
    100000,
    200000,
    500000,
    1000000,
    2000000,
    5000000,
    10000000,
  ];
  static const _imperialStops = <double>[
    10,
    20,
    50,
    100,
    200,
    500,
    1000,
    2000,
    5280,
    10560,
    26400,
    52800,
    105600,
    264000,
    528000,
    1056000,
    2640000,
    5280000,
    10560000,
    26400000,
  ];

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final centre = camera.center;
    final origin = camera.project(centre);
    final right = camera.unproject(origin + const math.Point<double>(100, 0));
    final metresPer100 = const Distance().as(LengthUnit.Meter, centre, right);
    if (!metresPer100.isFinite || metresPer100 <= 0) {
      return const SizedBox.shrink();
    }

    final metresPerPixel = metresPer100 / 100;
    final displayPerPixel =
        units.isMetric ? metresPerPixel : metresPerPixel * 3.28084;
    final stops = units.isMetric ? _metricStops : _imperialStops;
    var stop = stops.first;
    for (final candidate in stops) {
      if (candidate / displayPerPixel <= 120) {
        stop = candidate;
      } else {
        break;
      }
    }

    final width = stop / displayPerPixel;
    final metres = units.isMetric ? stop : stop / 3.28084;

    return Align(
      alignment: Alignment.bottomRight,
      child: Padding(
        padding: const EdgeInsets.only(right: 16, bottom: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              units.scaleBar(metres),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                shadows: [Shadow(blurRadius: 2, color: Colors.black54)],
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: width,
              height: 1.5,
              color: Colors.white,
              margin: const EdgeInsets.only(right: 2),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Chart panel (floating over the map) ──────────────────────────────────────

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({
    required this.child,
    this.tinted = false,
  });

  final Widget child;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final bg = tinted
        ? Color.alphaBlend(
            AppColors.data.withValues(alpha: 0.18),
            AppColors.chartPanel.withValues(alpha: 0.94),
          )
        : AppColors.chartPanel.withValues(alpha: 0.92);
    final border = tinted
        ? AppColors.data.withValues(alpha: 0.55)
        : AppColors.data.withValues(alpha: 0.16);
    final radius = BorderRadius.circular(AppRadius.md);

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: radius,
            border: Border.all(color: border, width: 1),
          ),
          child: child,
        ),
      ),
    );
  }
}

// ── Map chip (site type, horizontal scroller) ────────────────────────────────

class _MapChip extends StatelessWidget {
  const _MapChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? AppColors.signal
                : AppColors.chartPanel.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(
              color: selected
                  ? AppColors.signal
                  : AppColors.data.withValues(alpha: 0.18),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? AppColors.onCoral : AppColors.chartInk,
              letterSpacing: -0.1,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Filter button with active count ──────────────────────────────────────────

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Filters',
      child: _GlassPanel(
        tinted: count > 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: SizedBox(
            width: 50,
            height: 50,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(Icons.tune, size: 20, color: AppColors.chartInk),
                if (count > 0)
                  Positioned(
                    top: 9,
                    right: 9,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: const BoxDecoration(
                        color: AppColors.signal,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$count',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.onCoral,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Status chip (offline, country, heatmap) ──────────────────────────────────

class _MapStatusChip extends StatelessWidget {
  const _MapStatusChip({
    required this.icon,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.chartPanel.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.data.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.data),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.chartInk,
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            const Icon(Icons.close, size: 13, color: AppColors.chartInk3),
          ],
        ],
      ),
    );
    if (onTap == null) return chip;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: chip,
    );
  }
}

// ── Map control (layers, locate) ─────────────────────────────────────────────

class _MapFab extends StatelessWidget {
  const _MapFab({
    required this.icon,
    required this.onTap,
    this.tinted = false,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool tinted;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: _GlassPanel(
        tinted: tinted,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              icon,
              size: 21,
              color: tinted ? AppColors.data : AppColors.chartInk,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Map message (error / empty state) ─────────────────────────────────────────

class _MapMessage extends StatelessWidget {
  const _MapMessage({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.lg),
      constraints: const BoxConstraints(maxWidth: 320),
      decoration: BoxDecoration(
        color: _glassColor,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.data.withValues(alpha: 0.16)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 28, color: AppColors.chartInk3),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.chartInk,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.chartInk3,
              fontSize: 13,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.chartInk,
                side: BorderSide(
                  color: AppColors.data.withValues(alpha: 0.40),
                ),
                minimumSize: const Size(0, 40),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// What the search bar opens on: the terms this diver used last and the
/// sites nearest the chart centre, so search is never a blank field.
class _SearchSuggestions extends ConsumerWidget {
  const _SearchSuggestions({
    required this.origin,
    required this.recents,
    required this.onPickRecent,
    required this.onClose,
    required this.onClearRecents,
  });

  final LatLng origin;
  final List<String> recents;
  final ValueChanged<String> onPickRecent;
  final VoidCallback onClose;
  final VoidCallback onClearRecents;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nearbyAsync = ref.watch(nearbySitesProvider(origin));
    final units = ref.watch(unitsProvider);
    final labelStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.chartInk3,
          letterSpacing: 1.1,
        );

    return _GlassPanel(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 340),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (recents.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.xs,
                    0,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('RECENT SEARCHES', style: labelStyle),
                      ),
                      TextButton(
                        onPressed: onClearRecents,
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                ),
                for (final term in recents.take(4))
                  ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.history,
                      size: 18,
                      color: AppColors.chartInk3,
                    ),
                    title: Text(
                      term,
                      style: const TextStyle(
                        color: AppColors.chartInk,
                        fontSize: 14,
                      ),
                    ),
                    onTap: () => onPickRecent(term),
                  ),
                const Divider(height: 1),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Text('NEARBY DIVE SITES', style: labelStyle),
              ),
              nearbyAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
                error: (_, __) => Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    'Nearby sites could not be loaded.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                data: (sites) {
                  // The RPC includes the point itself when it is a dive site;
                  // "0 m away" is not a suggestion.
                  final nearby = sites.where((s) => s.distanceM > 0).toList();
                  if (nearby.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        'No dive sites near the chart centre.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    );
                  }
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final site in nearby.take(4))
                        ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.place_outlined,
                            size: 18,
                            color: AppColors.data,
                          ),
                          title: Text(
                            site.name,
                            style: const TextStyle(
                              color: AppColors.chartInk,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: _place(site) == null
                              ? null
                              : Text(
                                  _place(site)!,
                                  style: const TextStyle(
                                    color: AppColors.chartInk3,
                                    fontSize: 12,
                                  ),
                                ),
                          trailing: Text(
                            units.distanceKm(site.distanceM / 1000),
                            style: const TextStyle(
                              color: AppColors.chartInk3,
                              fontSize: 12,
                            ),
                          ),
                          onTap: () {
                            onClose();
                            context.push('/dive-sites/${site.id}');
                          },
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String? _place(NearbySite site) {
    final parts = [site.region, countryName(site.countryCode)]
        .whereType<String>()
        .where((p) => p.isNotEmpty)
        .toList();
    return parts.isEmpty ? null : parts.join(' · ');
  }
}
