import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/config/map_config.dart';
import '../../core/models/dive_site.dart';
import '../../core/models/enums.dart';
import '../../core/models/site_submission.dart';
import '../../core/settings/units.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/utils/country_names.dart';
import '../../core/widgets/ui_kit.dart';
import 'dive_sites_providers.dart';
import 'site_submissions_providers.dart';
import 'widgets/dive_map_layers.dart';

/// Propose a dive site that is not on the chart yet. The suggestion is held
/// for a moderator; it appears in your list below until it is reviewed.
class SuggestSiteScreen extends ConsumerStatefulWidget {
  const SuggestSiteScreen({super.key, this.initialLat, this.initialLng});

  /// The chart centre the diver tapped from, so the form opens on the spot
  /// they were already looking at.
  final double? initialLat;
  final double? initialLng;

  @override
  ConsumerState<SuggestSiteScreen> createState() => _SuggestSiteScreenState();
}

class _SuggestSiteScreenState extends ConsumerState<SuggestSiteScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _country = TextEditingController();
  final _region = TextEditingController();
  final _depthMin = TextEditingController();
  final _depthMax = TextEditingController();
  final _description = TextEditingController();
  final _notes = TextEditingController();

  LatLng? _point;
  int _mapFocus = 0;
  SiteDifficulty _difficulty = SiteDifficulty.beginner;
  SiteType _siteType = SiteType.reef;
  AccessType _access = AccessType.boat;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialLat != null && widget.initialLng != null) {
      _point = LatLng(widget.initialLat!, widget.initialLng!);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _country.dispose();
    _region.dispose();
    _depthMin.dispose();
    _depthMax.dispose();
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _useMyLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _snack('Location permission is needed to drop the pin on you.');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      );
      setState(() {
        _point = LatLng(position.latitude, position.longitude);
        _mapFocus++;
      });
    } catch (_) {
      _snack('Could not get your location. Check GPS and try again.');
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_point == null) {
      _snack('Add the site coordinates first.');
      return;
    }

    final units = ref.read(unitsProvider);
    setState(() => _sending = true);
    try {
      await ref.read(siteSubmissionsRepositoryProvider).submit(
            name: _name.text.trim(),
            countryCode: _country.text.trim().toUpperCase(),
            region: _region.text.trim().isEmpty ? null : _region.text.trim(),
            description: _description.text.trim().isEmpty
                ? null
                : _description.text.trim(),
            location: _point!,
            depthMin: units.depthFromDisplay(
              double.parse(_depthMin.text.trim()),
            ),
            depthMax: units.depthFromDisplay(
              double.parse(_depthMax.text.trim()),
            ),
            difficulty: _difficulty,
            siteType: _siteType,
            accessType: _access,
            notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          );
      ref.invalidate(mySiteSubmissionsProvider);
      if (mounted) {
        _snack('Sent for review. Thanks!');
        context.pop();
      }
    } catch (e) {
      setState(() => _sending = false);
      _snack('$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final units = ref.watch(unitsProvider);

    return Scaffold(
      body: Form(
        key: _formKey,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 16,
            16,
            BottomPadding.of(context, minimum: AppSpacing.xl),
          ),
          children: [
            PageHeader(
              kicker: 'Dive sites',
              title: 'Suggest a dive site',
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go('/map'),
            ).enter(context),
            const SizedBox(height: 16),
            Text(
              'Know a site that is missing from the chart? Tell us where it '
              'is and what it is like. A moderator checks it before it goes '
              'live.',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 14,
                height: 1.45,
                color: ink2On(context),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Site name'),
              validator: (v) =>
                  (v == null || v.trim().length < 3) ? 'Name the site' : null,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _region,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Region'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TextFormField(
                    controller: _country,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.next,
                    maxLength: 2,
                    decoration: const InputDecoration(
                      labelText: 'Country',
                      counterText: '',
                      hintText: 'IT',
                    ),
                    validator: (v) => (v == null || v.trim().length != 2)
                        ? '2-letter code'
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _depthMin,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Min depth (${units.depthUnit})',
                    ),
                    validator: _depthValidator,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TextFormField(
                    controller: _depthMax,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Max depth (${units.depthUnit})',
                    ),
                    validator: _depthValidator,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _Dropdown<SiteDifficulty>(
              label: 'Difficulty',
              value: _difficulty,
              items: SiteDifficulty.values,
              labelOf: (d) => d.label,
              onChanged: (d) => setState(() => _difficulty = d),
            ),
            const SizedBox(height: AppSpacing.md),
            _Dropdown<SiteType>(
              label: 'Site type',
              value: _siteType,
              items: SiteType.values,
              labelOf: (t) => t.label,
              onChanged: (t) => setState(() => _siteType = t),
            ),
            const SizedBox(height: AppSpacing.md),
            _Dropdown<AccessType>(
              label: 'Access',
              value: _access,
              items: AccessType.values,
              labelOf: (a) => a.label,
              onChanged: (a) => setState(() => _access = a),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SectionTitle('Coordinates'),
            _CoordinatePicker(
              point: _point,
              focus: _mapFocus,
              onChanged: (point) => setState(() => _point = point),
            ),
            const SizedBox(height: AppSpacing.sm),
            _CoordinateRow(point: _point, onLocate: _useMyLocation),
            const SizedBox(height: AppSpacing.sm),
            _NearSiteSearch(
              onPicked: (site) {
                setState(() {
                  _point = site.location;
                  _mapFocus++;
                  if (_country.text.trim().isEmpty) {
                    _country.text = site.countryCode;
                  }
                  if (_region.text.trim().isEmpty && site.region != null) {
                    _region.text = site.region!;
                  }
                });
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            TextFormField(
              controller: _description,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'What is the site like?',
                hintText: 'Entry, depth, marine life, hazards...',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _notes,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'How do you know it? (for the reviewer)',
                hintText: 'Local name, who dives it, chart reference...',
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppCta(
              enabled: !_sending,
              onTap: _submit,
              label: _sending ? 'Sending...' : 'Send for review',
            ),
            const SizedBox(height: AppSpacing.xl),
            const SectionTitle('Your suggestions'),
            const _MySuggestions(),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  String? _depthValidator(String? value) {
    final parsed = double.tryParse((value ?? '').trim());
    if (parsed == null || parsed < 0) return 'Number';
    return null;
  }
}

class _Dropdown<T> extends StatelessWidget {
  const _Dropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> items;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: items
          .map((item) => DropdownMenuItem(value: item, child: Text(labelOf(item))))
          .toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

class _CoordinatePicker extends StatefulWidget {
  const _CoordinatePicker({
    required this.point,
    required this.focus,
    required this.onChanged,
  });

  final LatLng? point;

  /// Bumped by the parent when the point came from outside (a known site or
  /// GPS), so the chart recentres; a tap on the chart only moves the pin.
  final int focus;
  final ValueChanged<LatLng> onChanged;

  @override
  State<_CoordinatePicker> createState() => _CoordinatePickerState();
}

class _CoordinatePickerState extends State<_CoordinatePicker> {
  final _controller = MapController();
  late double _zoom = widget.point == null ? 5 : 10;

  @override
  void didUpdateWidget(covariant _CoordinatePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final point = widget.point;
    if (point != null && widget.focus != oldWidget.focus) {
      _controller.move(point, 10);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final point = widget.point;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        height: 180,
        child: Stack(
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: point ?? const LatLng(38.0, 14.0),
                initialZoom: _zoom,
                minZoom: 2,
                maxZoom: 18,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onTap: (_, latlng) => widget.onChanged(latlng),
                onMapEvent: (event) {
                  final zoom = event.camera.zoom;
                  if ((zoom - _zoom).abs() >= 0.5) {
                    setState(() => _zoom = zoom);
                  }
                },
              ),
              children: [
                ...DiveMapLayers.basemap(DiveMapBasemap.ocean, zoom: _zoom),
                if (point != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: point,
                        width: 36,
                        height: 36,
                        child: Icon(
                          Icons.place,
                          size: 36,
                          color: scheme.primary,
                          shadows: const [
                            Shadow(blurRadius: 6, color: Colors.black54),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    point == null
                        ? 'Tap the chart to drop the pin'
                        : 'Tap the chart to move the pin',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Finds an existing site and starts the pin from it: easier than guessing
/// coordinates for a site that is only a reef away from one already charted.
class _NearSiteSearch extends ConsumerStatefulWidget {
  const _NearSiteSearch({required this.onPicked});

  final ValueChanged<DiveSite> onPicked;

  @override
  ConsumerState<_NearSiteSearch> createState() => _NearSiteSearchState();
}

class _NearSiteSearchState extends ConsumerState<_NearSiteSearch> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _query = value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppField(
          controller: _controller,
          onChanged: _onChanged,
          icon: Icons.search,
          placeholder: 'Start from a site you know…',
          chevron: false,
        ),
        if (_query.isNotEmpty)
          ref.watch(diveSiteSearchProvider(_query)).when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
                error: (_, __) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Search failed.',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: muted),
                  ),
                ),
                data: (sites) {
                  if (sites.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'No site matches.',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: muted),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final site in sites.take(5))
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.scuba_diving_outlined,
                            size: 20,
                          ),
                          title: Text(site.name),
                          subtitle: Text(
                            site.region ?? countryName(site.countryCode),
                          ),
                          trailing: const Icon(Icons.north_east, size: 16),
                          onTap: () {
                            widget.onPicked(site);
                            _controller.clear();
                            setState(() => _query = '');
                            FocusScope.of(context).unfocus();
                          },
                        ),
                    ],
                  );
                },
              ),
      ],
    );
  }
}

class _CoordinateRow extends StatelessWidget {
  const _CoordinateRow({required this.point, required this.onLocate});

  final LatLng? point;
  final VoidCallback onLocate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasPoint = point != null;
    return Row(
      children: [
        Icon(
          hasPoint ? Icons.place : Icons.place_outlined,
          size: 20,
          color: hasPoint ? scheme.primary : scheme.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            hasPoint
                ? '${point!.latitude.toStringAsFixed(5)}, '
                    '${point!.longitude.toStringAsFixed(5)}'
                : 'No coordinates yet',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ),
        TextButton.icon(
          onPressed: onLocate,
          icon: const Icon(Icons.my_location, size: 18),
          label: const Text('Use my location'),
        ),
      ],
    );
  }
}

class _MySuggestions extends ConsumerWidget {
  const _MySuggestions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mineAsync = ref.watch(mySiteSubmissionsProvider);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return mineAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      error: (_, __) => Text(
        'Your suggestions could not be loaded.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: muted),
      ),
      data: (rows) {
        if (rows.isEmpty) {
          return Text(
            'Nothing suggested yet.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: muted),
          );
        }
        return Column(
          children: rows.map((row) => _SubmissionTile(row: row)).toList(),
        );
      },
    );
  }
}

class _SubmissionTile extends ConsumerWidget {
  const _SubmissionTile({required this.row});

  final SiteSubmission row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final (color, icon) = switch (row.status) {
      SiteSubmissionStatus.open => (scheme.onSurfaceVariant, Icons.schedule),
      SiteSubmissionStatus.approved => (scheme.primary, Icons.check_circle),
      SiteSubmissionStatus.rejected => (scheme.error, Icons.cancel),
    };

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.name, style: Theme.of(context).textTheme.bodyMedium),
                Text(
                  [
                    row.status.label,
                    row.region ?? countryName(row.countryCode),
                  ].join(' · '),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: color,
                      ),
                ),
                if (row.status == SiteSubmissionStatus.rejected &&
                    row.reviewNote != null)
                  Text(
                    row.reviewNote!,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          if (row.status == SiteSubmissionStatus.approved &&
              row.createdSiteId != null)
            TextButton(
              onPressed: () =>
                  context.push('/dive-sites/${row.createdSiteId}'),
              child: const Text('View'),
            ),
          if (row.status == SiteSubmissionStatus.open)
            TextButton(
              onPressed: () => _withdraw(context, ref),
              child: const Text('Withdraw'),
            ),
        ],
      ),
    );
  }

  Future<void> _withdraw(BuildContext context, WidgetRef ref) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Withdraw suggestion?',
      message: '"${row.name}" will be removed from the review queue.',
      confirmLabel: 'Withdraw',
      cancelLabel: 'Keep',
      destructive: true,
    );
    if (confirmed != true) return;
    await ref.read(siteSubmissionsRepositoryProvider).withdraw(row.id);
    ref.invalidate(mySiteSubmissionsProvider);
  }
}
