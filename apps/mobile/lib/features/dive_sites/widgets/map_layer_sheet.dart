import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../core/config/map_config.dart';
import '../../../core/models/species.dart';
import '../../../core/sound/app_sound.dart';
import '../../../core/sound/tap_sound_region.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bottom_padding.dart';
import '../../../core/widgets/sound_toggles.dart';

class MapLayerSheet extends StatefulWidget {
  const MapLayerSheet({
    super.key,
    required this.basemap,
    required this.showContours,
    required this.showSeamarks,
    required this.showLiveCurrents,
    required this.showSpeciesHeatmap,
    required this.offlineCache,
    required this.cacheStats,
    this.heatmapSpecies,
    this.catalogueUpdated,
    required this.onBasemapChanged,
    required this.onContoursChanged,
    required this.onSeamarksChanged,
    required this.onLiveCurrentsChanged,
    required this.onSpeciesHeatmapChanged,
    required this.onOfflineCacheChanged,
    required this.onPickSpecies,
    this.scrollController,
  });

  final DiveMapBasemap basemap;
  final bool showContours;
  final bool showSeamarks;
  final bool showLiveCurrents;
  final bool showSpeciesHeatmap;
  final bool offlineCache;
  final String cacheStats;
  final Species? heatmapSpecies;
  /// Newest catalogue row behind the chart, when the answer carried a version.
  final DateTime? catalogueUpdated;
  final ValueChanged<DiveMapBasemap> onBasemapChanged;
  final ValueChanged<bool> onContoursChanged;
  final ValueChanged<bool> onSeamarksChanged;
  final ValueChanged<bool> onLiveCurrentsChanged;
  final ValueChanged<bool> onSpeciesHeatmapChanged;
  final ValueChanged<bool> onOfflineCacheChanged;

  /// Opens the species picker and returns the chosen species (or null if
  /// cancelled). The sheet uses the return value to update its own local
  /// state immediately; the caller may also persist/update its own state
  /// as a side effect.
  final Future<Species?> Function() onPickSpecies;
  final ScrollController? scrollController;

  static Future<void> show(
    BuildContext context, {
    required DiveMapBasemap basemap,
    required bool showContours,
    required bool showSeamarks,
    required bool showLiveCurrents,
    required bool showSpeciesHeatmap,
    required bool offlineCache,
    required String cacheStats,
    Species? heatmapSpecies,
    DateTime? catalogueUpdated,
    required ValueChanged<DiveMapBasemap> onBasemapChanged,
    required ValueChanged<bool> onContoursChanged,
    required ValueChanged<bool> onSeamarksChanged,
    required ValueChanged<bool> onLiveCurrentsChanged,
    required ValueChanged<bool> onSpeciesHeatmapChanged,
    required ValueChanged<bool> onOfflineCacheChanged,
    required Future<Species?> Function() onPickSpecies,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.98,
        expand: false,
        builder: (ctx, scrollController) => MapLayerSheet(
        basemap: basemap,
        showContours: showContours,
        showSeamarks: showSeamarks,
        showLiveCurrents: showLiveCurrents,
        showSpeciesHeatmap: showSpeciesHeatmap,
        offlineCache: offlineCache,
        cacheStats: cacheStats,
        heatmapSpecies: heatmapSpecies,
        catalogueUpdated: catalogueUpdated,
        onBasemapChanged: onBasemapChanged,
        onContoursChanged: onContoursChanged,
        onSeamarksChanged: onSeamarksChanged,
        onLiveCurrentsChanged: onLiveCurrentsChanged,
        onSpeciesHeatmapChanged: onSpeciesHeatmapChanged,
        onOfflineCacheChanged: onOfflineCacheChanged,
        onPickSpecies: onPickSpecies,
        scrollController: scrollController,
      ),
      ),
    );
  }

  @override
  State<MapLayerSheet> createState() => _MapLayerSheetState();
}

class _MapLayerSheetState extends State<MapLayerSheet> {
  // Local mirror of the layer state so the sheet's own UI (switches, selected
  // basemap stamp) reflects taps immediately. The bottom sheet is a separate
  // route from MapScreen, so a setState() on the parent does NOT rebuild this
  // widget.
  late DiveMapBasemap _basemap;
  late bool _showContours;
  late bool _showSeamarks;
  late bool _showLiveCurrents;
  late bool _showSpeciesHeatmap;
  late bool _offlineCache;
  Species? _heatmapSpecies;

  @override
  void initState() {
    super.initState();
    _basemap = widget.basemap;
    _showContours = widget.showContours;
    _showSeamarks = widget.showSeamarks;
    _showLiveCurrents = widget.showLiveCurrents;
    _showSpeciesHeatmap = widget.showSpeciesHeatmap;
    _offlineCache = widget.offlineCache;
    _heatmapSpecies = widget.heatmapSpecies;
  }

  Future<void> _handleSpeciesHeatmapToggle(bool value) async {
    if (value && _heatmapSpecies == null) {
      final picked = await widget.onPickSpecies();
      if (picked == null) return;
      setState(() {
        _showSpeciesHeatmap = true;
        _heatmapSpecies = picked;
      });
      widget.onSpeciesHeatmapChanged(true);
      return;
    }
    setState(() => _showSpeciesHeatmap = value);
    widget.onSpeciesHeatmapChanged(value);
  }

  Future<void> _handlePickSpecies() async {
    final picked = await widget.onPickSpecies();
    if (picked == null) return;
    setState(() {
      _heatmapSpecies = picked;
      _showSpeciesHeatmap = true;
    });
    widget.onSpeciesHeatmapChanged(true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.lg),
        ),
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          controller: widget.scrollController,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.lg,
          ).copyWith(
            bottom: BottomPadding.of(context, minimum: AppSpacing.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: scheme.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'MAP LAYERS',
                style: textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text('Dive map layers', style: textTheme.headlineSmall),
              Text(
                'Basemaps, depth, currents & heatmaps',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // ── Basemap section ──────────────────────────────────────────
              const _SectionHeader(label: 'Basemap'),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: DiveMapBasemap.values.map((mode) {
                  final preset = MapConfig.basemap(mode);
                  final selected = _basemap == mode;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _basemap = mode);
                      widget.onBasemapChanged(mode);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: selected ? scheme.onSurface : null,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: selected ? scheme.onSurface : scheme.outline,
                        ),
                      ),
                      child: Text(
                        preset.label,
                        style: textTheme.labelMedium?.copyWith(
                          color: selected
                              ? scheme.surface
                              : scheme.onSurfaceVariant,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),

              // ── Overlays section ─────────────────────────────────────────
              const _SectionHeader(label: 'Overlays'),
              const SizedBox(height: AppSpacing.xs),

              _OverlayTile(
                icon: Icons.waves_outlined,
                title: 'Depth isolines',
                subtitle: 'EMODnet — slope & wall planning',
                value: _showContours,
                onChanged: (v) {
                  setState(() => _showContours = v);
                  widget.onContoursChanged(v);
                },
              ),
              _OverlayTile(
                icon: Icons.anchor,
                title: 'Nautical marks',
                subtitle: 'OpenSeaMap moorings & hazards',
                value: _showSeamarks,
                onChanged: (v) {
                  setState(() => _showSeamarks = v);
                  widget.onSeamarksChanged(v);
                },
              ),
              _OverlayTile(
                icon: Icons.air,
                title: 'Surface currents (model)',
                subtitle: 'Open-Meteo Marine — arrow direction and speed',
                value: _showLiveCurrents,
                onChanged: (v) {
                  setState(() => _showLiveCurrents = v);
                  widget.onLiveCurrentsChanged(v);
                },
              ),
              _OverlayTile(
                icon: Icons.thermostat_outlined,
                title: 'Species heatmap',
                subtitle:
                    _heatmapSpecies?.displayName() ?? 'Pick a species to overlay',
                value: _showSpeciesHeatmap,
                onChanged: _handleSpeciesHeatmapToggle,
              ),

              if (_showSpeciesHeatmap)
                Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpacing.xs,
                    top: AppSpacing.xs,
                    bottom: AppSpacing.sm,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                      ),
                      onPressed: _handlePickSpecies,
                      icon: const Icon(Icons.pets_outlined, size: 14),
                      label: Text(
                        _heatmapSpecies == null
                            ? 'Choose species'
                            : 'Change species',
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: AppSpacing.md),

              // ── Cache section ────────────────────────────────────────────
              const _SectionHeader(label: 'Offline cache'),
              const SizedBox(height: AppSpacing.xs),

              _OverlayTile(
                icon: Icons.save_outlined,
                title: 'Offline tile cache',
                subtitle:
                    '${widget.cacheStats} · basemap + overlays, ${MapConfig.tileCacheMaxTiles} tiles max',
                value: _offlineCache,
                onChanged: (v) {
                  setState(() => _offlineCache = v);
                  widget.onOfflineCacheChanged(v);
                },
              ),
              if (widget.catalogueUpdated != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Catalogue updated '
                  '${DateFormat.yMMMd().format(widget.catalogueUpdated!)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],

              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: scheme.outline),
                ),
                child: Text(
                  'Currents are an ~8 km surface model; each site card shows the model time. Tiles and overlays are cached for offline use when the cache is on.',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                    height: 1.5,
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

// ── Section header ──────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: 1.2,
              ),
        ),
        const SizedBox(height: 6),
        Container(height: 1, color: scheme.outline),
      ],
    );
  }
}

// ── Overlay tile ────────────────────────────────────────────────────────────────

class _OverlayTile extends StatelessWidget {
  const _OverlayTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SoundToggleRegion(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            AppSound.play(SoundMoment.toggle);
            onChanged(!value);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: scheme.outline)),
            ),
            child: Row(
              children: [
                Icon(icon, size: 20, color: scheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                SoundSwitch(
                  value: value,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
