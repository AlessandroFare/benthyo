import 'dart:async' show Timer, unawaited;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/map_config.dart';
import '../../core/map/dive_map_tile_cache.dart';
import '../../core/models/dive_site.dart';
import '../../core/models/dive_site_filters.dart';
import '../../core/models/enums.dart';
import '../../core/models/nearby_site.dart';
import '../../core/models/species.dart';
import '../../core/offline/site_catalog_cache.dart';
import '../../core/settings/units.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/country_names.dart';
import '../../core/utils/num_x.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/widgets/spring_sheet.dart';
import '../operators/operators_providers.dart';
import 'dive_sites_providers.dart';
import 'map_explore_providers.dart';
import '../species/species_providers.dart';
import 'services/marine_currents_service.dart';
import 'widgets/dive_map_layers.dart';
import 'widgets/map_filter_sheet.dart';
import 'widgets/map_layer_sheet.dart';
import 'widgets/map_explore_sheet.dart';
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

/// Three lines at 10 px / 1.4 (the chart credit's maximum) plus breathing
/// room: what the bottom-left dataset switch must clear to never sit on the
/// attribution.
const _chartCreditReserve = 42.0;

/// Hairline between the chart rail pill's buttons.
final _railDivider = Container(
  width: 24,
  height: 1,
  color: Colors.white.withValues(alpha: 0.14),
);

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key, this.locateOnOpen = false});

  /// Centre the chart on the diver as soon as it opens. Used by the onboarding,
  /// where "the chart near you" is the first thing they came to see.
  final bool locateOnOpen;

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen>
    with SingleTickerProviderStateMixin {
  /// Width of the site page on the inner display's spread.
  static const _sitePanelWidth = 280.0;

  final _mapController = MapController();
  late final AnimationController _cameraAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  LatLng? _cameraFrom;
  LatLng? _cameraTo;
  double _zoomFrom = 0;
  double _zoomTo = 0;

  /// The Explore sheet's centre while it is open (see build).
  LatLng? _exploreAnchor;

  /// The Explore sheet's current height, so map controls ride above it.
  double _sheetHeight = mapExploreSheetHeight;
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _searchDebounce;
  Timer? _boundsDebounce;
  List<DiveSiteMapPoint> _points = const [];
  List<ClusterMarker> _markers = const [];
  int _total = 0;
  bool _pointsLoading = false;
  Object? _pointsError;

  /// True when the points on screen came from the offline catalogue.
  bool _pointsOffline = false;

  /// The off-by-default wreck layer: registry wrecks, not dive sites.
  bool _showWrecks = false;
  List<WreckPoint> _wrecks = const [];

  /// Explore charts either the dive sites or the dive centres. Only one
  /// dataset is on the map at a time, so the two never read as one layer.
  bool _showCentres = false;
  bool _centresLoading = false;
  Object? _centresError;
  List<ClusterMarker> _centreMarkers = const [];
  List<ClusterMarker> _centreVisible = const [];

  /// The filter set the current points answer. The catalogue is loaded once
  /// and clustered on the device, so only a filter change asks again.
  DiveSiteFilters? _loadedFilters;
  DiveSiteFilters? _loadingFilters;

  /// The whole answer behind the chart, with the search applied per frame.
  /// A settled search reads this instead of downloading the catalogue again.
  List<DiveSiteMapPoint>? _catalogue;
  DiveSiteFilters? _catalogueFilters;

  /// Newest `dive_sites.updated_at` behind the chart, for the layer sheet.
  DateTime? _catalogueUpdated;
  int _loadSeq = 0;
  String _query = '';
  List<String> _recentSearches = const [];
  DiveSite? _selectedSite;
  DiveMapBasemap _basemap = DiveMapBasemap.ocean;

  /// Kept in sync with the camera: the Ocean chart swaps its tiles at zoom 9.5.
  double _zoom = 6;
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
    // Fly the camera between nearby cards instead of teleporting: a diver
    // scrolling the sheet should see the chart travel to the next pin.
    _cameraAnim.addListener(() {
      final from = _cameraFrom;
      final to = _cameraTo;
      if (from == null || to == null || !_mapReady) return;
      final t = Curves.easeOutCubic.transform(_cameraAnim.value);
      _mapController.move(
        LatLng(
          from.latitude + (to.latitude - from.latitude) * t,
          from.longitude + (to.longitude - from.longitude) * t,
        ),
        _zoomFrom + (_zoomTo - _zoomFrom) * t,
      );
    });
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
    setState(() {
      _query = q;
      if (_showCentres) _filterCentres();
    });
    if (_showCentres) {
      if (q.isNotEmpty) _fitToMarkers(_centreVisible);
      return;
    }
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted || _showCentres) return;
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
          DiveMapBasemap.values.asNameMap()[saved] ?? DiveMapBasemap.ocean;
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

  /// A card in the Explore sheet: open its preview, from the loaded points
  /// when the chart has it and by id otherwise.
  Future<void> _openSiteById(String id) async {
    final point = _points.where((p) => p.id == id).firstOrNull;
    if (point != null) {
      await _selectPoint(point);
      return;
    }
    final site = await ref.read(diveSiteProvider(id).future);
    if (!mounted || site == null) return;
    _selectSite(site);
  }

  /// The Explore sheet scrolled to a site: bring the chart onto it, lifting
  /// its centre above the sheet so the pin is not hidden behind the cards.
  void _focusSiteById(String id) {
    if (!_mapReady) return;
    final point = _points.where((p) => p.id == id).firstOrNull;
    if (point == null) return;
    _searchFocus.unfocus();
    final camera = _mapController.camera;
    final latSpan = camera.visibleBounds.north - camera.visibleBounds.south;
    final target = LatLng(
      point.location.latitude - latSpan * 0.12,
      point.location.longitude,
    );
    final zoom = math.max(camera.zoom, 11.0);
    if (MediaQuery.disableAnimationsOf(context)) {
      _mapController.move(target, zoom);
      return;
    }
    _cameraFrom = camera.center;
    _cameraTo = target;
    _zoomFrom = camera.zoom;
    _zoomTo = zoom;
    _cameraAnim.forward(from: 0);
  }

  /// One request per filter set: every point comes back, then zoom, pan and
  /// search are local (the landing chart's behaviour). A cached answer paints
  /// first and the catalogue version decides whether the network is needed.
  Future<void> _loadPoints() async {
    if (!mounted) return;
    final filters = ref.read(diveSiteFiltersProvider);
    // A rebuilt filter instance can carry the same values: one answer per
    // filter set is enough, and this is a multi-megabyte answer.
    if (_loadedFilters == filters && _pointsError == null) return;
    if (_loadingFilters == filters) return;
    _loadingFilters = filters;
    final seq = ++_loadSeq;
    // The catalogue is fetched without the free-text query; the search runs on
    // the device over every point already in memory.
    final base = filters.copyWith(clearQuery: true);
    setState(() {
      _pointsLoading = true;
      _pointsError = null;
    });
    try {
      final repository = ref.read(diveSitesRepositoryProvider);

      if (_catalogue != null && _catalogueFilters == base) {
        _showPoints(filters);
        return;
      }

      // The offline copy opens the chart before the network answers, on every
      // platform that keeps one.
      final cached = await SiteCatalogCache.readMapPoints(base.mapCacheKey);
      if (!mounted || seq != _loadSeq) return;
      if (cached != null) {
        final answer = parseMapPointsAnswer(cached, offline: false);
        _catalogue = answer.points;
        _catalogueFilters = base;
        _catalogueUpdated = _catalogueDate(answer.version);
        _showPoints(filters);
        final version = await repository.fetchCatalogVersion();
        if (!mounted || seq != _loadSeq) return;
        if (version != null && version == answer.version) return;
      }

      late final MapPointsAnswer result;
      try {
        result = await repository.fetchAllMapPoints(base);
      } catch (_) {
        // A cold catalogue can hit the database's statement timeout; one quiet
        // retry makes the first open of the chart a wait, not an error screen.
        await Future<void>.delayed(const Duration(milliseconds: 900));
        if (!mounted || seq != _loadSeq) return;
        result = await repository.fetchAllMapPoints(base);
      }
      if (!mounted || seq != _loadSeq) return;
      _catalogue = result.points;
      _catalogueFilters = base;
      _catalogueUpdated = _catalogueDate(result.version);
      _showPoints(filters, offline: result.offline);
    } catch (error) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _pointsLoading = false;
        _pointsError = error;
      });
    } finally {
      // A failed or superseded load must not block the next attempt.
      if (seq == _loadSeq) _loadingFilters = null;
    }
  }

  /// Paints the visible slice of the in-memory catalogue. The search runs here,
  /// over name and region, so a settled query never downloads the answer again.
  void _showPoints(
    DiveSiteFilters filters, {
    bool? offline,
  }) {
    final catalogue = _catalogue;
    if (catalogue == null) return;
    final q = filters.query.trim().toLowerCase();
    final points = q.isEmpty
        ? catalogue
        : [
            for (final point in catalogue)
              if ((point.name ?? '').toLowerCase().contains(q) ||
                  (point.region ?? '').toLowerCase().contains(q))
                point,
          ];
    final markers = [
      for (final point in points)
        ClusterMarker(
          id: point.id ?? '',
          point: point.location,
          label: point.name,
          siteType: point.siteType,
          depthM: point.depthMax?.toDouble(),
        ),
      if (_showWrecks)
        for (final wreck in _wrecks)
          if (q.isEmpty || wreck.name.toLowerCase().contains(q))
            ClusterMarker(
              id: wreck.id,
              point: LatLng(wreck.lat, wreck.lng),
              label: wreck.name,
              siteType: SiteType.wreck,
              depthM: wreck.depthMax,
              isWreck: true,
            ),
    ];
    setState(() {
      _points = points;
      // Built once per load: the layer indexes it and must not see a new
      // list on every frame, or it would re-project 50k points each build.
      _markers = markers;
      _total = points.length;
      _pointsLoading = false;
      if (offline != null) _pointsOffline = offline;
      _loadedFilters = filters;
    });
  }

  /// Turns the registry wreck layer on or off. Wrecks are fetched once, on
  /// demand: they are not dive sites and never in the offline catalogue.
  Future<void> _toggleWrecks() async {
    if (_showWrecks) {
      setState(() => _showWrecks = false);
      _showPoints(ref.read(diveSiteFiltersProvider));
      return;
    }
    try {
      final wrecks = await ref.read(wreckMapPointsProvider.future);
      if (!mounted) return;
      setState(() {
        _wrecks = wrecks;
        _showWrecks = true;
      });
      _showPoints(ref.read(diveSiteFiltersProvider));
    } catch (_) {
      // No signal: leave the layer off rather than draw a wrong map.
    }
  }

  void _showWreckSheet(ClusterMarker marker) {
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    showSpringBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(marker.label ?? 'Wreck', style: textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.sm),
              Text(
                [
                  if (marker.depthM != null && marker.depthM! > 0)
                    ref.read(unitsProvider).depth(marker.depthM!),
                  'registry wreck, unverified',
                ].join(' · '),
                style: textTheme.bodySmall?.copyWith(color: muted),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'From the public wreck registry. It is not a Benthyo dive site; '
                'nothing here has been dived or verified by us.',
                style: textTheme.bodySmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A filter is a place the diver asked to see: once its points land, move the
  /// chart onto them. Clearing every filter leaves the camera where the diver
  /// put it.
  Future<void> _reloadAndFit(DiveSiteFilters next) async {
    await _loadPoints();
    if (!mounted || _showCentres || next.isEmpty) return;
    _fitToMarkers(_markers);
  }

  /// Moves the camera so every given pin is on screen: one point opens at street
  /// level, a country at regional level, a worldwide result at the globe.
  void _fitToMarkers(List<ClusterMarker> markers) {
    if (!_mapReady || markers.isEmpty) return;
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(
          [for (final marker in markers) marker.point],
        ),
        padding: const EdgeInsets.all(64),
        maxZoom: markers.length == 1 ? 11 : 9,
      ),
    );
  }

  /// Centre pins load lazily, the first time the diver flips the chart over.
  Future<void> _loadCentres() async {
    if (_centreMarkers.isNotEmpty || _centresLoading) return;
    setState(() {
      _centresLoading = true;
      _centresError = null;
    });
    try {
      final points = await ref.read(operatorMapPointsProvider.future);
      if (!mounted) return;
      setState(() {
        _centreMarkers = [
          for (final point in points)
            ClusterMarker(
              id: point.id,
              point: point.location,
              label: point.name,
              isCentre: true,
            ),
        ];
        _centresLoading = false;
        _filterCentres();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _centresLoading = false;
        _centresError = error;
      });
    }
  }

  /// The search field filters the centre pins by name, in place.
  void _filterCentres() {
    final q = _query.trim().toLowerCase();
    _centreVisible = q.isEmpty
        ? _centreMarkers
        : [
            for (final marker in _centreMarkers)
              if ((marker.label ?? '').toLowerCase().contains(q)) marker,
          ];
  }

  void _toggleDataset(bool centres) {
    if (centres == _showCentres) return;
    _searchDebounce?.cancel();
    _searchFocus.unfocus();
    setState(() {
      _showCentres = centres;
      _selectedSite = null;
      _query = '';
      _filterCentres();
    });
    _searchController.clear();
    // The field is now empty, so the site query it drove must be too, or the
    // chart would come back filtered by a search the diver can no longer see.
    final filters = ref.read(diveSiteFiltersProvider);
    if (filters.query.isNotEmpty) {
      ref.read(diveSiteFiltersProvider.notifier).state =
          filters.copyWith(clearQuery: true);
    }
    if (centres) unawaited(_loadCentres());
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

  /// A search result: remember the term, close the panel, bring the site up.
  /// From the centre chart it also switches back, or the preview sheet would
  /// open over a map with no pin for that site.
  void _goToSite(DiveSite site) {
    unawaited(_recordSearch(site.name));
    _searchFocus.unfocus();
    if (_showCentres) {
      _toggleDataset(false);
      if (_mapReady) _mapController.move(site.location, 12);
    }
    _selectSite(site);
  }

  /// A centre result: its pin only exists on the centre chart, so switch the
  /// dataset over before moving onto it.
  void _goToCentre(OperatorMapPoint centre) {
    unawaited(_recordSearch(centre.name));
    _toggleDataset(true);
    if (_mapReady) _mapController.move(centre.location, 12);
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
    _cameraAnim.dispose();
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
      catalogueUpdated: _catalogueUpdated,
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

  /// Nearby suggestions key on the chart centre. Snap it to a 0.1° grid so a
  /// pan does not create a new provider family and a new RPC every frame.
  LatLng _suggestionsOrigin(LatLng? fallback) {
    final center = _mapReady
        ? _mapController.camera.center
        : (fallback ?? const LatLng(38.0, 14.0));
    double snap(double value) => (value * 10).roundToDouble() / 10;
    return LatLng(snap(center.latitude), snap(center.longitude));
  }

  /// `dive_site_catalog_version()` is "<count>:<max updated_at>"; the layer
  /// sheet shows the date part.
  DateTime? _catalogueDate(String? version) {
    final match = RegExp(r'(\d{4}-\d{2}-\d{2})').firstMatch(version ?? '');
    return match == null ? null : DateTime.tryParse(match.group(1)!);
  }

  @override
  Widget build(BuildContext context) {
    final filters = ref.watch(diveSiteFiltersProvider);
    final savedView = ref.read(mapViewStateProvider);
    if (!_mapReady) _zoom = (savedView?.zoom ?? 6).clamp(_minZoom, _maxZoom);
    // New filters mean new points, even though the camera has not moved. The
    // chart stays as it is until they arrive; it is never gated on a request.
    ref.listen(diveSiteFiltersProvider, (previous, next) {
      if (previous != next) unawaited(_reloadAndFit(next));
    });
    final online = ref.watch(isOnlineStreamProvider).valueOrNull;
    // The chart comes from the offline catalogue when there is no network or
    // the last request failed and the saved answer was served instead.
    final chartFromCache = online == false || _pointsOffline;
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

    // The search panel owns the field while it is open, so the chip row and
    // the map controls step aside. An empty query shows the recent/nearby
    // panel; a typed query shows live matches instead of nothing.
    final searchOpen = _searchFocus.hasFocus && _selectedSite == null;
    final showSuggestions = !_showCentres && searchOpen && _query.isEmpty;
    final showSearchResults = searchOpen && _query.isNotEmpty;
    final showPanel = showSuggestions || showSearchResults;
    // The Explore sheet is the resting state of the chart: it steps aside for
    // a search, a selected site and the centres dataset, which have their own
    // surfaces at the bottom of the screen.
    final showExploreSheet =
        !_showCentres && !searchOpen && _selectedSite == null;
    // The sheet's nearby list is anchored when it opens: the camera flies as
    // the cards move, and re-keying the provider on every frame of that flight
    // both spammed the server and could land on empty water mid-animation.
    if (!showExploreSheet) {
      _exploreAnchor = null;
    } else {
      final current = _userLocation ??
          (_mapReady
              ? _mapController.camera.center
              : (savedView?.center ?? const LatLng(38.0, 14.0)));
      _exploreAnchor ??= current;
      if (_userLocation != null) _exploreAnchor = _userLocation;
    }
    final sheetCenter = _exploreAnchor ??
        (_userLocation ??
            (_mapReady
                ? _mapController.camera.center
                : (savedView?.center ?? const LatLng(38.0, 14.0))));
    final markers = _showCentres ? _centreVisible : _markers;
    final rail = MainNavigationBar.useRail(context);
    // On the spread the open site is the right page, so the chart's own
    // controls stop where that page begins instead of sliding under it.
    final rightPage = rail && _selectedSite != null;
    final overlayRight = (rail ? MainNavigationBar.railWidth(context) : 0.0) +
        (rightPage ? _sitePanelWidth : 0.0) +
        AppSpacing.md;
    // The toggle/scale/credit overlays sit above the floating tab bar when
    // the explore sheet is hidden (centres dataset). footprint = max(system
    // inset, bar 70 + 16 bottom padding). paddingOf cannot be used here: this
    // build context is above the Scaffold's extendBody MediaQuery wrapper,
    // so it only sees the system inset (0 on web) and the overlays would
    // slide under the pill.
    final viewBottom = MediaQuery.viewPaddingOf(context).bottom;
    final navBottom = viewBottom > 86 ? viewBottom : 86.0;

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      // The body runs under the floating tab bar: the explore sheet and the
      // chart reach the screen edge, and the pill floats over them. Without
      // this the scaffold's dark ground showed as a black band between the
      // sheet and the bar.
      extendBody: true,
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
                  // North-up like the landing chart: a pinch cannot rotate it.
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    // One wheel notch (~100px) is one zoom level, like the
                    // landing chart; Flutter's 0.005 default halves that.
                    scrollWheelVelocity: 0.01,
                  ),
                  // Stops the chart from wandering off the sheet: past this the
                  // whole world is a small island floating on grey.
                  cameraConstraint: CameraConstraint.containCenter(
                    bounds: LatLngBounds(
                      const LatLng(-85, -180),
                      const LatLng(85, 180),
                    ),
                  ),
                  backgroundColor: AppColors.mapPanel,
                  onTap: (_, __) {
                    _searchFocus.unfocus();
                    setState(() => _selectedSite = null);
                  },
                  onMapReady: () {
                    _mapReady = true;
                    _updateMarineBounds(immediate: true);
                    unawaited(
                      _loadPoints().then((_) {
                        if (widget.locateOnOpen && mounted) {
                          unawaited(_locateMe());
                        }
                      }),
                    );
                  },
                  onMapEvent: (event) {
                    if (event is MapEventMoveEnd) _updateMarineBounds();
                    // The Ocean chart hands over to imagery at zoom 9.5, so a
                    // zoom keeps the tile stack honest (quarter-level steps).
                    final zoom = event.camera.zoom;
                    if ((zoom - _zoom).abs() >= 0.25) {
                      setState(() => _zoom = zoom);
                    }
                  },
                ),
                children: [
                  ...DiveMapLayers.basemap(
                    _basemap,
                    zoom: _zoom,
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
                    markers: markers,
                    selectedId: _selectedSite?.id,
                    onClusterTap: (items) {
                      // Fit the group rather than jumping to a fixed zoom: a
                      // two-site cluster at zoom 10 lands both sites just off
                      // screen, so the chart looks empty after the tap.
                      _mapController.fitCamera(
                        CameraFit.bounds(
                          bounds: LatLngBounds.fromPoints(
                            items.map((m) => m.point).toList(),
                          ),
                          padding: const EdgeInsets.all(72),
                          maxZoom: 15,
                        ),
                      );
                    },
                    onMarkerTap: (marker) {
                      if (marker.isWreck) {
                        _showWreckSheet(marker);
                        return;
                      }
                      if (_showCentres) {
                        context.push('/operators/${marker.id}');
                        return;
                      }
                      final point =
                          _points.where((p) => p.id == marker.id).firstOrNull;
                      if (point != null) _selectPoint(point);
                    },
                  ),
                  _ChartScaleBar(
                    units: units,
                    bottomInset:
                        showExploreSheet ? _sheetHeight + 8 : navBottom + 8,
                  ),
                  // Plain chart credit line: the RichAttributionWidget adds
                  // the flutter_map logo and an info button that read as
                  // noise on the chart.
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        10,
                        0,
                        96,
                        showExploreSheet ? _sheetHeight + 12 : navBottom + 12,
                      ),
                      child: Text(
                        [
                          MapConfig.basemap(_basemap).attribution ?? 'Benthyo',
                          [
                            if (_showContours) 'EMODnet isolines',
                            if (_showSeamarks) 'OpenSeaMap',
                            if (_showLiveCurrents) 'Open-Meteo Marine',
                          ].join(' · '),
                        ].where((line) => line.isNotEmpty).join('\n'),
                        maxLines: 3,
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
          if (!_showCentres && _pointsLoading && _total == 0)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (!_showCentres && _pointsError != null && _points.isEmpty)
            Center(
              child: _MapMessage(
                icon: Icons.cloud_off_outlined,
                title: 'The chart could not load',
                subtitle: 'Check your connection and try again.',
                actionLabel: 'Retry',
                onAction: _loadPoints,
              ),
            ),
          if (!_showCentres &&
              _pointsError == null &&
              !_pointsLoading &&
              _loadedFilters != null &&
              _total == 0)
            Center(
              child: _MapMessage(
                icon: Icons.search_off,
                title: 'No dive sites match',
                subtitle: 'Clear a filter or try a wider search.',
                actionLabel: 'Reset filters',
                onAction: _resetFilters,
              ),
            ),
          if (_showCentres && _centresLoading)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (_showCentres && _centresError != null && _centreMarkers.isEmpty)
            Center(
              child: _MapMessage(
                icon: Icons.cloud_off_outlined,
                title: 'The centres could not load',
                subtitle: 'Check your connection and try again.',
                actionLabel: 'Retry',
                onAction: _loadCentres,
              ),
            ),
          if (_showCentres &&
              !_centresLoading &&
              _centresError == null &&
              _centreMarkers.isNotEmpty &&
              _centreVisible.isEmpty)
            Center(
              child: _MapMessage(
                icon: Icons.search_off,
                title: 'No centres match',
                subtitle: 'Clear the search to see every centre.',
                actionLabel: 'Clear search',
                onAction: () {
                  _searchController.clear();
                  setState(() {
                    _query = '';
                    _filterCentres();
                  });
                },
              ),
            ),

          // ── Top overlays: search, filters, site types ────────────────────
          SafeArea(
            right: !rail,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                overlayRight,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        // Airbnb search pill (REDESIGN/04): white, full
                        // radius, the one three-layer floating shadow
                        // (03 §3, ink-tinted), coral orb at the right edge.
                        // Same controller/focus/debounce as before; the orb
                        // fires the keyboard submit handler.
                        child: Container(
                          height: 64,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius:
                                BorderRadius.circular(AppRadius.full),
                            border: Border.all(
                              color: _searchFocus.hasFocus
                                  ? AppColors.ink
                                  : AppColors.outlineInteractive,
                              width: _searchFocus.hasFocus ? 2 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    AppColors.ink.withValues(alpha: 0.02),
                                blurRadius: 0,
                                spreadRadius: 1,
                              ),
                              BoxShadow(
                                color:
                                    AppColors.ink.withValues(alpha: 0.04),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                              BoxShadow(
                                color:
                                    AppColors.ink.withValues(alpha: 0.10),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              const SizedBox(width: AppSpacing.md),
                              const Icon(
                                Icons.search,
                                size: 20,
                                color: AppColors.ink2,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  focusNode: _searchFocus,
                                  textInputAction: TextInputAction.search,
                                  onSubmitted: _applySearch,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium!
                                      .copyWith(
                                        color: AppColors.ink,
                                        fontSize: 15,
                                      ),
                                  cursorColor: AppColors.ink,
                                  // Collapsed + no borders: the theme's
                                  // enabledBorder would otherwise draw a pill
                                  // around the hint text on web.
                                  decoration: InputDecoration(
                                    isCollapsed: true,
                                    filled: false,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    // A true label, not a hint: never floats, so
                                    // it keeps the single-line 64dp pill shape.
                                    floatingLabelBehavior:
                                        FloatingLabelBehavior.never,
                                    labelText: _showCentres
                                        ? 'Search centres'
                                        : 'Search dive sites',
                                    labelStyle: Theme.of(context)
                                        .textTheme
                                        .bodyMedium!
                                        .copyWith(
                                          color: AppColors.muted,
                                          fontSize: 15,
                                        ),
                                  ),
                                ),
                              ),
                              if (_query.isNotEmpty)
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    _searchController.clear();
                                    if (_showCentres) return;
                                    final f = ref.read(diveSiteFiltersProvider);
                                    ref
                                        .read(diveSiteFiltersProvider.notifier)
                                        .state = f.copyWith(clearQuery: true);
                                  },
                                  child: const SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Center(
                                      child: Icon(
                                        Icons.close,
                                        size: 18,
                                        color: AppColors.ink2,
                                      ),
                                    ),
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Semantics(
                                  button: true,
                                  label: 'Search',
                                  onTap: () =>
                                      _applySearch(_searchController.text),
                                  child: Tooltip(
                                    message: 'Search',
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () =>
                                          _applySearch(_searchController.text),
                                      child: Container(
                                        width: 48,
                                        height: 48,
                                        decoration: const BoxDecoration(
                                          color: AppColors.signal,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.search,
                                          size: 22,
                                          color: AppColors.onSignal,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      if (!_showCentres)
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
                        origin: _suggestionsOrigin(savedView?.center),
                        recents: _recentSearches,
                        onPickRecent: _applySearch,
                        onClose: () => _searchFocus.unfocus(),
                        onClearRecents: _clearRecentSearches,
                      ),
                    ),
                  if (showSearchResults)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.sm),
                      child: _SearchResults(
                        query: _query,
                        centresFirst: _showCentres,
                        onPickSite: _goToSite,
                        onPickCentre: _goToCentre,
                      ),
                    ),
                  if (!_showCentres && !showPanel) ...[
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      height: 48,
                      // The row scrolls; fade the right edge so a clipped chip
                      // reads as "more to the right", not as a layout bug.
                      child: ShaderMask(
                        shaderCallback: (rect) => const LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.white,
                            Colors.white,
                            Colors.transparent,
                          ],
                          stops: [0.0, 0.92, 1.0],
                        ).createShader(rect),
                        blendMode: BlendMode.dstIn,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.zero,
                          children: [
                            _MapChip(
                              icon: Icons.grid_view_outlined,
                              // No count until points land: "All 0" during
                              // load reads as a false empty catalogue.
                              label: _pointsLoading && _total == 0
                                  ? 'All'
                                  : 'All ${_total.humanizedCount()}',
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
                                icon: siteTypeIcon(type),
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
                            const SizedBox(width: 6),
                            _MapChip(
                              icon: Icons.anchor,
                              label: 'Wrecks',
                              selected: _showWrecks,
                              onTap: _toggleWrecks,
                            ),
                            const SizedBox(width: AppSpacing.xl),
                          ],
                        ),
                      ),
                    ),
                    if (chartFromCache ||
                        filters.countryCode != null ||
                        (_showSpeciesHeatmap && _heatmapSpecies != null))
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            if (chartFromCache)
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
          if (!showPanel)
            Positioned(
              right: overlayRight,
              top: MediaQuery.paddingOf(context).top + 124,
              child: _GlassPanel(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MapFab(
                        bare: true,
                        icon: anyOverlay
                            ? Icons.layers
                            : Icons.layers_outlined,
                        tinted: anyOverlay,
                        onTap: _openLayerSheet,
                        tooltip: 'Map layers',
                      ),
                      _railDivider,
                      _MapFab(
                        bare: true,
                        icon: Icons.my_location,
                        tinted: _userLocation != null,
                        onTap: _locateMe,
                        tooltip: 'Centre on my location',
                      ),
                      if (!_showCentres) ...[
                        _railDivider,
                        _MapFab(
                          bare: true,
                          icon: Icons.add_location_alt_outlined,
                          onTap: _suggestSite,
                          tooltip: 'Suggest a missing site',
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

          // ── Chart dataset switch (dive sites / dive centres) ─────────────
          // Bottom-left, above the chart credit line (which gets three lines of
          // 10 px text); small enough that it reads as a map control. It steps
          // aside once the sheet is pulled up, where the map is only a backdrop.
          if (!showPanel && _sheetHeight < 260)
            Positioned(
              left: AppSpacing.md,
              bottom: (showExploreSheet ? _sheetHeight + 12 : navBottom + 12) +
                  _chartCreditReserve +
                  8,
              child: _DatasetToggle(
                centres: _showCentres,
                onChanged: _toggleDataset,
              ),
            ),

          // ── Explore sheet (nearby / top sightings) ──────────────────────
          if (showExploreSheet)
            Positioned(
              left: 0,
              right: rail ? MainNavigationBar.railWidth(context) : 0,
              bottom: 0,
              child: MapExploreSheet(
                center: sheetCenter,
                onBrowse: () => context.push(
                  '/explore?lat=${sheetCenter.latitude}'
                  '&lng=${sheetCenter.longitude}',
                ),
                onFocusSite: _focusSiteById,
                onOpenSite: _openSiteById,
                onHeightChanged: (height) {
                  if ((height - _sheetHeight).abs() < 0.5) return;
                  setState(() => _sheetHeight = height);
                },
              ),
            ),

          // ── Site preview sheet ────────────────────────────────────────────
          // Inner display: the preview is the right page of the spread, with
          // the fold in the gutter before it. Outer display: a sheet.
          if (_selectedSite != null)
            rail
                ? Positioned(
                    top: 0,
                    bottom: 0,
                    right: MainNavigationBar.railWidth(context),
                    width: _sitePanelWidth,
                    child: SitePreviewSheet(
                      site: _selectedSite!,
                      distanceKm: distanceKm,
                      docked: true,
                      onClose: () => setState(() => _selectedSite = null),
                    ),
                  )
                : Align(
                    alignment: Alignment.bottomCenter,
                    child: SitePreviewSheet(
                      site: _selectedSite!,
                      distanceKm: distanceKm,
                      onClose: () => setState(() => _selectedSite = null),
                    ),
                  ),

          // The tabs ride the system column on the inner display; the chart
          // stays full-bleed underneath them.
          if (rail)
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              child: SizedBox(
                width: MainNavigationBar.railWidth(context),
                child: const MainNavigationBar(currentRoute: '/map'),
              ),
            ),
        ],
      ),
      bottomNavigationBar:
          rail ? null : const MainNavigationBar(currentRoute: '/map'),
    );
  }
}

// ── Scale bar ─────────────────────────────────────────────────────────────────

/// A chart scale bar in the diver's units. The package [Scalebar] is metric
/// only, so this picks a round distance that fits the map at the current zoom.
class _ChartScaleBar extends StatelessWidget {
  const _ChartScaleBar({required this.units, this.bottomInset = 10});

  final Units units;
  final double bottomInset;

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
        padding: EdgeInsets.only(right: 16, bottom: bottomInset),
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

/// The map's control platter, drawn as real liquid glass: the same dark chart
/// tint, but with a live refraction/frost/specular-rim pass so the map reads
/// through the edges. This is the one place in the app where glass belongs —
/// floating chrome over live content — so it is the only surface that uses it
/// (the dark nav pill stays a deliberate opaque object; list cards stay flat).
class _GlassPanel extends StatelessWidget {
  const _GlassPanel({
    required this.child,
    this.tinted = false,
  });

  final Widget child;
  final bool tinted;

  static const _panel = Color(0xB807242F); // chartPanel at ~72%

  static const LiquidGlassSettings _settings = LiquidGlassSettings(
    glassColor: _panel,
    thickness: 20,
    blur: 12,
    frost: 2,
    frostOpacity: 0.5,
    blurWeight: 1.0,
    refractiveIndex: 1.16,
    chromaticAberration: 0.004,
    saturation: 1.2,
    lightIntensity: 0.4,
    rimShade: 0.6,
    rimShadeEnds: 0.2,
    rimLight: 0.5,
    bodyShade: 0.15,
    shadowElevation: 1,
  );

  /// Active/selected controls take a data-colour tint, as before.
  static final LiquidGlassSettings _tintedSettings = _settings.copyWith(
    glassColor:
        Color.alphaBlend(AppColors.data.withValues(alpha: 0.22), _panel),
  );

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      useOwnLayer: true,
      clipBehavior: Clip.antiAlias,
      shape: const LiquidRoundedSuperellipse(borderRadius: AppRadius.md),
      settings: tinted ? _tintedSettings : _settings,
      child: child,
    );
  }
}

// ── Map chip (site type, horizontal scroller) ────────────────────────────────

class _MapChip extends StatelessWidget {
  const _MapChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.deep
                  : AppColors.chartPanel.withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(
                color: selected
                    ? AppColors.deep
                    : AppColors.outlineInteractiveDark,
              ),
            ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? Colors.white : AppColors.chartInk3,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? Colors.white : AppColors.chartInk,
                  letterSpacing: -0.1,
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

// ── Filter button with active count ──────────────────────────────────────────

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // White circle matched to the search pill (REDESIGN/04): same floating
    // surface and 64px height, so the pair reads as one search row.
    return Tooltip(
      message: 'Filters',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.ink.withValues(alpha: 0.02),
                blurRadius: 0,
                spreadRadius: 1,
              ),
              BoxShadow(
                color: AppColors.ink.withValues(alpha: 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
              BoxShadow(
                color: AppColors.ink.withValues(alpha: 0.10),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(Icons.tune, size: 22, color: AppColors.ink),
              if (count > 0)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 18,
                    height: 18,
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
    return Semantics(
      button: true,
      label: 'Remove filter $label',
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(child: chip),
        ),
      ),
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
    this.bare = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool tinted;
  final String? tooltip;

  /// No own glass panel: the button sits inside the shared rail pill, so the
  /// tint shows only in the icon colour.
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final button = InkWell(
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
    );
    return Tooltip(
      message: tooltip ?? '',
      child: bare ? button : _GlassPanel(tinted: tinted, child: button),
    );
  }
}

// ── Dataset switch (dive sites / dive centres) ───────────────────────────────

/// Two chart layers in one small, tight pill, low on the left and clear of the
/// chart credit line. No glass shell: the container hugs the two segments the
/// way the Explore mockup's switch does.
class _DatasetToggle extends StatelessWidget {
  const _DatasetToggle({required this.centres, required this.onChanged});

  final bool centres;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    // Transparent padding carries the 48dp touch target without showing a
    // shell bigger than the pills inside it.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.chartPanel.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: AppColors.outlineInteractiveDark),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DatasetSegment(
              label: 'Dive sites',
              icon: Icons.scuba_diving,
              selected: !centres,
              onTap: () => onChanged(false),
            ),
            const SizedBox(width: 2),
            _DatasetSegment(
              label: 'Centres',
              icon: Icons.storefront_outlined,
              selected: centres,
              onTap: () => onChanged(true),
            ),
          ],
        ),
      ),
    );
  }
}

class _DatasetSegment extends StatelessWidget {
  const _DatasetSegment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: 32,
          child: Center(
            child: AnimatedContainer(
              duration: reduce
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: selected ? AppColors.signal : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 15,
                    color: selected ? AppColors.onCoral : AppColors.chartInk3,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w600,
                      color:
                          selected ? AppColors.onCoral : AppColors.chartInk,
                    ),
                  ),
                ],
              ),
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

/// Live matches for what the diver has typed: dive sites by name or region and
/// dive centres by name. Tapping one closes the field and moves the chart onto
/// it. Before this the chart showed nothing while typing and only reacted on
/// submit, so a search felt dead until it was over.
class _SearchResults extends ConsumerWidget {
  const _SearchResults({
    required this.query,
    required this.centresFirst,
    required this.onPickSite,
    required this.onPickCentre,
  });

  final String query;

  /// The centre chart lists centres before sites, so a diver browsing centres
  /// sees their own dataset answer first.
  final bool centresFirst;

  final ValueChanged<DiveSite> onPickSite;
  final ValueChanged<OperatorMapPoint> onPickCentre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sitesAsync = ref.watch(diveSiteSearchProvider(query));
    final centresAsync = ref.watch(operatorSearchProvider(query));
    final labelStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.chartInk3,
          letterSpacing: 1.1,
        );

    final sites = sitesAsync.valueOrNull ?? const <DiveSite>[];
    final centres = centresAsync.valueOrNull ?? const <OperatorMapPoint>[];
    final loading = sitesAsync.isLoading || centresAsync.isLoading;

    final siteSection = _section(
      label: 'DIVE SITES',
      labelStyle: labelStyle,
      tiles: [
        for (final site in sites.take(6))
          ListTile(
            dense: true,
            leading: const Icon(
              Icons.place_outlined,
              size: 18,
              color: AppColors.data,
            ),
            title: Text(
              site.name,
              style: const TextStyle(color: AppColors.chartInk, fontSize: 14),
            ),
            subtitle: _subtitle([site.region, countryName(site.countryCode)]),
            onTap: () => onPickSite(site),
          ),
      ],
    );
    final centreSection = _section(
      label: 'DIVE CENTRES',
      labelStyle: labelStyle,
      tiles: [
        for (final centre in centres.take(6))
          ListTile(
            dense: true,
            leading: const Icon(
              Icons.storefront_outlined,
              size: 18,
              color: AppColors.chartInk3,
            ),
            title: Text(
              centre.name,
              style: const TextStyle(color: AppColors.chartInk, fontSize: 14),
            ),
            onTap: () => onPickCentre(centre),
          ),
      ],
    );

    return _GlassPanel(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 340),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading && sites.isEmpty && centres.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else if (sites.isEmpty && centres.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    // A failed request is not an empty catalogue: say which,
                    // or a diver reads "nothing matches" for a dead network.
                    sitesAsync.hasError || centresAsync.hasError
                        ? 'Search is unavailable right now.'
                        : 'Nothing matches "$query".',
                    style: const TextStyle(
                      color: AppColors.chartInk3,
                      fontSize: 14,
                    ),
                  ),
                )
              else ...[
                if (centresFirst) ...[
                  centreSection,
                  siteSection
                ] else ...[
                  siteSection,
                  centreSection,
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// A titled group of result rows; an empty group renders nothing at all.
  Widget _section({
    required String label,
    required TextStyle? labelStyle,
    required List<Widget> tiles,
  }) {
    if (tiles.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Text(label, style: labelStyle),
        ),
        ...tiles,
      ],
    );
  }

  static Widget? _subtitle(List<String?> parts) {
    final value =
        parts.whereType<String>().where((p) => p.isNotEmpty).join(' · ');
    if (value.isEmpty) return null;
    return Text(
      value,
      style: const TextStyle(color: AppColors.chartInk3, fontSize: 12),
    );
  }
}
