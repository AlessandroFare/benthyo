import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/models/enums.dart';
import '../../core/models/site_submission.dart';
import '../../core/settings/units.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/utils/country_names.dart';
import '../../core/widgets/app_scaffold.dart';
import 'site_submissions_providers.dart';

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
    final textTheme = Theme.of(context).textTheme;

    return AppScaffold(
      title: 'Suggest a dive site',
      body: Form(
        key: _formKey,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppSpacing.md).copyWith(
        bottom: BottomPadding.of(context, minimum: AppSpacing.md),
      ),
          children: [
            Text(
              'Know a site that is missing from the chart? Tell us where it '
              'is and what it is like. A moderator checks it before it goes '
              'live.',
              style: textTheme.bodyMedium,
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
            const SectionHeader(title: 'Coordinates'),
            _CoordinateRow(point: _point, onLocate: _useMyLocation),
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
            FilledButton(
              onPressed: _sending ? null : _submit,
              child: Text(_sending ? 'Sending...' : 'Send for review'),
            ),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(title: 'Your suggestions'),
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Withdraw suggestion?'),
        content: Text('"${row.name}" will be removed from the review queue.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(siteSubmissionsRepositoryProvider).withdraw(row.id);
    ref.invalidate(mySiteSubmissionsProvider);
  }
}
