import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/dive_site.dart';
import '../../../core/models/dive_site_filters.dart';
import '../../../core/models/enums.dart';
import '../../../core/settings/units.dart';
import '../../../core/sound/app_sound.dart';
import '../../../core/sound/tap_sound_region.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/num_x.dart';
import '../../../core/widgets/edge_fade.dart';
import '../../../core/utils/country_names.dart';
import '../dive_sites_providers.dart';

/// Top of the max-depth slider, in metres. Sitting at the top means "no
/// maximum", so a diver who wants the deep technical sites is not cut off by
/// the filter.
const double _maxFilterDepthM = 100;

/// Bottom sheet for editing the active [DiveSiteFilters] on the map
/// screen. Chart language: ruled sections, square stamps, one signal
/// "Apply" button.
///
/// The height is bounded to 80% of the screen so the user can still see
/// the map behind the scrim.
class MapFilterSheet extends ConsumerStatefulWidget {
  const MapFilterSheet({super.key});

  /// Opens the sheet. Use from a button on the map screen.
  static Future<void> show(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => const MapFilterSheet(),
    );
  }

  @override
  ConsumerState<MapFilterSheet> createState() => _MapFilterSheetState();
}

class _MapFilterSheetState extends ConsumerState<MapFilterSheet> {
  late DiveSiteFilters _draft;

  @override
  void initState() {
    super.initState();
    _draft = ref.read(diveSiteFiltersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final units = ref.watch(unitsProvider);
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, scroll) {
        return Material(
          color: AppColors.chartPanel,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppRadius.xl),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.chartRule,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FILTER SITES',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.data,
                            ),
                          ),
                          Text(
                            'Narrow the chart',
                            style: theme.textTheme.headlineLarge?.copyWith(
                              color: AppColors.chartInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_draft.activeCount > 0)
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _draft = DiveSiteFilters.empty;
                          });
                        },
                        icon: const Icon(Icons.refresh, size: 18),
                        label: Text('Clear (${_draft.activeCount.humanizedCount()})'),
                      ),
                    IconButton(
                      tooltip: 'Close filters',
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close, color: AppColors.chartInk2),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scroll,
                  padding: EdgeInsets.zero,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _SearchField(
                        initial: _draft.query,
                        onChanged: (v) => setState(
                          () => _draft = _draft.copyWith(query: v),
                        ),
                      ),
                    ),
                    // Matches under the field as it is typed: the diver picks a
                    // named site instead of typing a term and hoping the chart
                    // has one. Tapping applies that name and closes the sheet.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _SearchFieldResults(
                        query: _draft.query,
                        onPick: (site) {
                          ref.read(diveSiteFiltersProvider.notifier).state =
                              _draft.copyWith(query: site.name);
                          Navigator.of(ctx).pop();
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    _Section(
                      title: 'Country',
                      flushChild: true,
                      child: _CountryChips(
                        selected: _draft.countryCode,
                        onSelect: (c) => setState(() {
                          _draft = c == null
                              ? _draft.copyWith(clearCountry: true)
                              : _draft.copyWith(countryCode: c);
                        }),
                      ),
                    ),
                    _Section(
                      title: 'Difficulty',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final d in SiteDifficulty.values)
                            _ChoiceChip(
                              label: d.label,
                              selected: _draft.difficulty == d,
                              onTap: () => setState(() {
                                _draft = _draft.difficulty == d
                                    ? _draft.copyWith(clearDifficulty: true)
                                    : _draft.copyWith(difficulty: d);
                              }),
                            ),
                        ],
                      ),
                    ),
                    _Section(
                      title: 'Site type',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final t in SiteType.values)
                            _ChoiceChip(
                              label: t.label,
                              selected: _draft.siteType == t,
                              onTap: () => setState(() {
                                _draft = _draft.siteType == t
                                    ? _draft.copyWith(clearSiteType: true)
                                    : _draft.copyWith(siteType: t);
                              }),
                            ),
                        ],
                      ),
                    ),
                    _Section(
                      title: 'Access',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final a in AccessType.values)
                            _ChoiceChip(
                              label: a.label,
                              selected: _draft.accessType == a,
                              onTap: () => setState(() {
                                _draft = _draft.accessType == a
                                    ? _draft.copyWith(clearAccessType: true)
                                    : _draft.copyWith(accessType: a);
                              }),
                            ),
                        ],
                      ),
                    ),
                    _Section(
                      title: 'Marine life',
                      child: _CritterGroupChips(
                        selected: _draft.critterGroupId,
                        onSelect: (id) => setState(() {
                          _draft = id == null
                              ? _draft.copyWith(clearCritterGroup: true)
                              : _draft.copyWith(critterGroupId: id);
                        }),
                      ),
                    ),
                    _Section(
                      title: 'Max depth (${units.depthUnit})',
                      child: _RangeSlider(
                        units: units,
                        min: _draft.minDepth?.toDouble() ?? 0,
                        max: _draft.maxDepth?.toDouble() ?? _maxFilterDepthM,
                        onMinChanged: (v) => setState(() {
                          _draft = v == 0
                              ? _draft.copyWith(clearMinDepth: true)
                              : _draft.copyWith(
                                  minDepth: units.depthFromDisplay(v).round(),
                                );
                        }),
                        onMaxChanged: (v) => setState(() {
                          _draft = v ==
                                  units.displayDepth(_maxFilterDepthM).toDouble()
                              ? _draft.copyWith(clearMaxDepth: true)
                              : _draft.copyWith(
                                  maxDepth: units.depthFromDisplay(v).round(),
                                );
                        }),
                      ),
                    ),
                    _Section(
                      title: 'Sort by',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in DiveSiteSort.values)
                            _ChoiceChip(
                              label: s.label,
                              selected: _draft.sortBy == s,
                              onTap: () => setState(() {
                                _draft = _draft.copyWith(sortBy: s);
                              }),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: MetaData(
                      metaData: const SoundToggleMarker(),
                      child: SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Verified sites only',
                          style: TextStyle(color: AppColors.chartInk),
                        ),
                        subtitle: const Text(
                          'Hide sites that have not been verified by an editor',
                          style: TextStyle(color: AppColors.chartInk3),
                        ),
                        activeThumbColor: AppColors.data,
                        value: _draft.verifiedOnly,
                        onChanged: (v) {
                          AppSound.play(SoundMoment.toggle);
                          setState(() {
                            _draft = _draft.copyWith(verifiedOnly: v);
                          });
                        },
                      ),
                    ),
                    ),
                    const SizedBox(height: 96),
                  ],
                ),
              ),
              _ApplyBar(
                count: _draft.activeCount,
                onApply: () {
                  ref.read(diveSiteFiltersProvider.notifier).state = _draft;
                  Navigator.of(ctx).pop();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.flushChild = false,
  });

  final String title;
  final Widget child;
  final bool flushChild;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              title.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.chartInk3,
                  ),
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(height: 1, color: AppColors.chartRule),
          ),
          const SizedBox(height: 10),
          if (flushChild)
            child
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: child,
            ),
        ],
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoundToggleRegion(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: selected ? AppColors.data : null,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: selected ? AppColors.data : AppColors.chartRule,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              AppSound.play(SoundMoment.toggle);
              onTap();
            },
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 8,
              ),
              child: Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: selected ? AppColors.chartGround : AppColors.chartInk,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Marine-life group chips. Groups nobody has sighted yet are hidden: a filter
/// that can only ever return nothing is noise. The label carries the site
/// count so the choice is informed.
class _CritterGroupChips extends ConsumerWidget {
  const _CritterGroupChips({required this.selected, required this.onSelect});
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(critterGroupsProvider);
    return groups.when(
      data: (list) {
        final shown = list.where((g) => g.siteCount > 0).toList();
        if (shown.isEmpty) {
          return Text(
            'No marine life logged at these sites yet',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.chartInk3,
                ),
          );
        }
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in shown)
              _ChoiceChip(
                label: '${g.name} · ${g.siteCount.humanizedCount()}',
                selected: selected == g.id,
                onTap: () => onSelect(selected == g.id ? null : g.id),
              ),
          ],
        );
      },
      loading: () => const Center(
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      error: (e, _) => Text(
        'Could not load marine life',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
      ),
    );
  }
}

class _CountryChips extends ConsumerWidget {
  const _CountryChips({required this.selected, required this.onSelect});
  final String? selected;
  final ValueChanged<String?> onSelect;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final countries = ref.watch(availableCountriesProvider);
    return countries.when(
      data: (list) => SizedBox(
        height: 44,
        child: EdgeFade(
          child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          scrollDirection: Axis.horizontal,
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (ctx, i) {
            final c = list[i];
            return _ChoiceChip(
              label: '${c.code} · ${c.name}',
              selected: selected == c.code,
              onTap: () => onSelect(selected == c.code ? null : c.code),
            );
          },
        ),
        ),
      ),
      loading: () => const Center(
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      error: (e, _) => Text(
        'Could not load countries',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
      ),
    );
  }
}

class _SearchField extends StatefulWidget {
  const _SearchField({required this.initial, required this.onChanged});
  final String initial;
  final ValueChanged<String> onChanged;
  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  late final TextEditingController _c;

  @override
  void initState() {
    super.initState();
    _c = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      onChanged: widget.onChanged,
      style: const TextStyle(color: AppColors.chartInk),
      cursorColor: AppColors.data,
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.chartInset,
        prefixIcon: const Icon(Icons.search, color: AppColors.chartInk3),
        hintText: 'Search by name or region',
        hintStyle: const TextStyle(color: AppColors.chartInk3),
        suffixIcon: _c.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  _c.clear();
                  widget.onChanged('');
                },
                icon: const Icon(
                  Icons.clear,
                  size: 18,
                  color: AppColors.chartInk3,
                ),
              ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.chartRule),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.data),
        ),
      ),
    );
  }
}

class _RangeSlider extends StatelessWidget {
  const _RangeSlider({
    required this.units,
    required this.min,
    required this.max,
    required this.onMinChanged,
    required this.onMaxChanged,
  });
  final Units units;
  final double min;
  final double max;
  final ValueChanged<double> onMinChanged;
  final ValueChanged<double> onMaxChanged;
  @override
  Widget build(BuildContext context) {
    final bound = units.displayDepth(_maxFilterDepthM).toDouble();
    final displayMin = units.displayDepth(min).toDouble();
    final displayMax = units.displayDepth(max).toDouble();
    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 2,
            activeTrackColor: AppColors.data,
            inactiveTrackColor: AppColors.chartRule,
            thumbColor: AppColors.chartInk,
            overlayColor: AppColors.data.withValues(alpha: 0.12),
            rangeThumbShape: const RoundRangeSliderThumbShape(
              enabledThumbRadius: 6,
            ),
            showValueIndicator: ShowValueIndicator.never,
          ),
          child: RangeSlider(
            min: 0,
            max: bound,
            // 1 m per step in metric; imperial just gets finer.
            divisions: _maxFilterDepthM.round(),
            values: RangeValues(displayMin, displayMax),
            labels: RangeLabels(
              '${displayMin.round()}',
              '${displayMax.round()}',
            ),
            onChanged: (v) {
              onMinChanged(v.start);
              onMaxChanged(v.end);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                units.depth(min),
                style: const TextStyle(color: AppColors.chartInk2),
              ),
              Text(
                units.depth(max),
                style: const TextStyle(color: AppColors.chartInk2),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ApplyBar extends StatelessWidget {
  const _ApplyBar({required this.count, required this.onApply});
  final int count;
  final VoidCallback onApply;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.chartPanel,
          border: Border(
            top: BorderSide(color: AppColors.chartRule),
          ),
        ),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: onApply,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.signal,
              foregroundColor: AppColors.onCoral,
              textStyle: text.labelLarge?.copyWith(
                fontSize: 15,
                color: AppColors.onCoral,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
            child: Text(
              count == 0
                  ? 'Show all sites'
                  : 'Apply ${count.humanizedCount()} filter${count == 1 ? '' : 's'}',
            ),
          ),
        ),
      ),
    );
  }
}

/// Live site matches for the sheet's search field. Silent on an empty query.
class _SearchFieldResults extends ConsumerWidget {
  const _SearchFieldResults({required this.query, required this.onPick});

  final String query;
  final ValueChanged<DiveSite> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final term = query.trim();
    if (term.isEmpty) return const SizedBox.shrink();
    return ref.watch(diveSiteSearchProvider(term)).when(
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const SizedBox.shrink(),
          data: (sites) {
            if (sites.isEmpty) return const SizedBox.shrink();
            return Column(
              children: [
                for (final site in sites.take(5))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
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
                    subtitle: Text(
                      [
                        if (site.region != null) site.region!,
                        countryName(site.countryCode),
                      ].join(' · '),
                      style: const TextStyle(
                        color: AppColors.chartInk3,
                        fontSize: 12,
                      ),
                    ),
                    onTap: () => onPick(site),
                  ),
              ],
            );
          },
        );
  }
}
