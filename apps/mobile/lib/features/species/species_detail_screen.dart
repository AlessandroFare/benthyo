import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/models/species.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/num_x.dart';
import '../../core/utils/string_x.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/species_thumb.dart';
import '../../core/widgets/spring_sheet.dart';
import '../../core/widgets/ui_kit.dart';
import '../discovery/widgets/seasonal_forecast_card.dart';
import '../dive_sites/map_explore_providers.dart';
import 'similar_species_carousel.dart';
import 'species_providers.dart';

/// "Photo: author · licence", dropping the licence when the author string
/// already repeats it (species.blue writes "… / Wikimedia Commons (CC BY-SA 4.0)").
/// CC BY / CC BY-SA require naming the author wherever the photo is shown.
String? _imageCredit(Species species) {
  // Congener fallback: the photo is of another species in the same genus and
  // must say so, with that species' own licence line when we have it.
  if (species.isCongenerPhoto) {
    final name = species.congenerName;
    final author =
        (species.metadata['congener_attribution'] as String?)?.trim() ?? '';
    final license =
        (species.metadata['congener_license'] as String?)?.trim() ?? '';
    final base = name == null
        ? 'Photo of a close relative (same genus)'
        : 'Photo of $name, same genus';
    if (author.isEmpty) return base;
    return license.isEmpty ? '$base · $author' : '$base · $author · $license';
  }
  if (species.isFamilyPhoto) {
    final name = species.familyPhotoName;
    final author =
        (species.metadata['family_attribution'] as String?)?.trim() ?? '';
    final license =
        (species.metadata['family_license'] as String?)?.trim() ?? '';
    final fam = species.family;
    final base = name == null
        ? 'Photo of a relative (same family)'
        : 'Photo of $name${fam == null ? '' : ', same family $fam'}';
    if (author.isEmpty) return base;
    return license.isEmpty ? '$base · $author' : '$base · $author · $license';
  }
  final author = (species.imageAttribution ?? '').trim();
  final license = (species.imageLicense ?? '').trim();
  final noun = species.imageSource == 'wikimedia_illustration'
      ? 'Illustration'
      : 'Photo';
  if (author.isEmpty && license.isEmpty) return null;
  if (author.isEmpty) return license;
  String squash(String s) =>
      s.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
  if (license.isEmpty || squash(author).contains(squash(license))) {
    return '$noun: $author';
  }
  return '$noun: $author · $license';
}

class SpeciesDetailScreen extends ConsumerWidget {
  const SpeciesDetailScreen({super.key, required this.speciesId});

  final String speciesId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speciesAsync = ref.watch(speciesProvider(speciesId));

    return AppScaffold(
      showBack: false,
      body: AsyncValueWidget(
        value: speciesAsync,
        // Typed skeleton at the real hero/stats sizes: a load past 1s must
        // not sit on a full-screen spinner (01b high).
        loading: const _SpeciesDetailSkeleton(),
        onRetry: () => ref.invalidate(speciesProvider(speciesId)),
        data: (species) {
          if (species == null) {
            return EmptyState(
              icon: Icons.phishing_outlined,
              title: 'Species not found',
              subtitle: 'This species is not in the guide.',
              actionLabel: 'Go back',
              onAction: () => context.canPop() ? context.pop() : null,
            );
          }
          return Column(
            children: [
              Expanded(child: _SpeciesBody(species: species)),
              _ActionBar(speciesId: speciesId),
            ],
          );
        },
      ),
    );
  }
}

/// Typed placeholder while the species row loads: the 330dp hero block and
/// the chip + three fact cards below it, at their real sizes. Dummy shapes
/// are paint only; semantics are excluded.
class _SpeciesDetailSkeleton extends StatelessWidget {
  const _SpeciesDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            Container(height: 330, color: AppColors.abyss),
            const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SkeletonBox(
                        width: 96,
                        height: 24,
                        radius: AppRadius.full,
                      ),
                      SizedBox(width: 6),
                      SkeletonBox(
                        width: 120,
                        height: 24,
                        radius: AppRadius.full,
                      ),
                    ],
                  ),
                  SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: SkeletonBox(
                          height: 72,
                          radius: AppRadius.lg,
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: SkeletonBox(
                          height: 72,
                          radius: AppRadius.lg,
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: SkeletonBox(
                          height: 72,
                          radius: AppRadius.lg,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: AppSpacing.md),
                  SkeletonBox(height: 88, radius: AppRadius.lg),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpeciesBody extends StatelessWidget {
  const _SpeciesBody({required this.species});

  final Species species;

  @override
  Widget build(BuildContext context) {
    final credit = _imageCredit(species);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _Hero(species: species, credit: credit),
        Transform.translate(
          offset: const Offset(0, -28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: groundOn(context),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.hero),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Chips(species: species),
                const SizedBox(height: AppSpacing.md),
                _Facts(species: species),
                const SizedBox(height: AppSpacing.md),
                SeasonalForecastCard(speciesId: species.id),
                const SizedBox(height: AppSpacing.md),
                _WhereToFind(speciesId: species.id),
                const SizedBox(height: AppSpacing.sm),
                _Taxonomy(species: species),
                if (species.description?.trim().isNotEmpty ?? false) ...[
                  const SizedBox(height: AppSpacing.sm),
                  _About(description: species.description!),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SimilarSpeciesCarousel(speciesId: species.id),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.species, required this.credit});

  final Species species;
  final String? credit;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final imageUrl = species.displayImageUrl;
    final hasPhoto = imageUrl != null;
    final topInset = MediaQuery.paddingOf(context).top;

    return SizedBox(
      height: 330,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasPhoto)
            Hero(
              tag: 'species-${species.id}',
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                fadeInDuration:
                    MediaQuery.maybeDisableAnimationsOf(context) ?? false
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                fadeInCurve: Curves.easeOut,
                placeholder: (context, url) => Container(
                  color: AppColors.abyss,
                ),
                errorWidget: (context, url, error) => SpeciesThumb(
                  width: double.infinity,
                  height: 330,
                  variant: species.displayName().hashCode,
                  group: species.critterGroupName,
                  initials: species.binomialInitials,
                ),
              ),
            )
          else
            Hero(
              tag: 'species-${species.id}',
              child: SpeciesThumb(
                width: double.infinity,
                height: 330,
                variant: species.displayName().hashCode,
                group: species.critterGroupName,
                initials: species.binomialInitials,
              ),
            ),
          // Two scrims: one for the back control, one for the name.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.center,
                colors: [Color(0x66000000), Color(0x00000000)],
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                // Gate-finale render probe: with begin at centre the title
                // block (bottom:44) starts where scrim alpha is still ~0,
                // so glyph-adjacent photo pixels failed AA. Start higher.
                begin: Alignment(0, -0.3),
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xE6052F3A)],
              ),
            ),
          ),
          Positioned(
            left: 16,
            top: topInset + 12,
            child: AppIconButton.back(
              context,
              dark: true,
              onTap: () => context.pop(),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 44,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  species.displayName(),
                  style: text.displayLarge?.copyWith(
                    color: Colors.white,
                    fontSize: 38,
                    height: 1.02,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  species.scientificName,
                  style: text.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.95),
                    fontStyle: FontStyle.italic,
                  ),
                ),
                if (credit != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      credit!,
                      style: text.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.species});

  final Species species;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[
      if (species.critterGroupName != null)
        _Chip(label: species.critterGroupName!),
      if (species.family != null) _Chip(label: species.family!),
      if (species.conservationStatus != null)
        _Chip(
          label: 'IUCN ${species.conservationStatus!.dbValue}',
          background: AppColors.signal.withValues(alpha: 0.12),
          foreground: AppColors.signal,
        ),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 6, runSpacing: 6, children: chips);
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    this.background,
    this.foreground,
  });

  final String label;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background ?? insetOn(context),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
          color: background == null ? ruleOn(context) : Colors.transparent,
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground ?? ink2On(context),
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts({required this.species});

  final Species species;

  @override
  Widget build(BuildContext context) {
    final min = species.minDepthM;
    final max = species.maxDepthM;
    final depth = min == null && max == null
        ? '—'
        : min == null
            ? '${max!.round()} m'
            : max == null
                ? '${min.round()} m'
                : '${min.round()}–${max.round()} m';
    final length =
        species.typicalLengthCm == null || species.typicalLengthCm == 0
            ? '—'
            : '${species.typicalLengthCm!.round()} cm';
    final status = species.conservationStatus?.dbValue ?? '—';
    final depthFill = ((max ?? min ?? 0) / 100).clamp(0.06, 1.0);
    final lengthFill = ((species.typicalLengthCm ?? 0) / 200).clamp(0.06, 1.0);
    const statusFill = {
      'LC': 0.15,
      'NT': 0.35,
      'VU': 0.55,
      'EN': 0.75,
      'CR': 0.95,
      'EW': 1.0,
      'EX': 1.0,
    };

    return Row(
      children: [
        Expanded(
          child:
              _FactCard(value: depth, label: 'Typical depth', fill: depthFill),
        ),
        const SizedBox(width: 8),
        Expanded(
          child:
              _FactCard(value: length, label: 'Max length', fill: lengthFill),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _FactCard(
            value: status,
            label: 'IUCN status',
            fill: statusFill[status] ?? 0.3,
          ),
        ),
      ],
    );
  }
}

class _FactCard extends StatelessWidget {
  const _FactCard({
    required this.value,
    required this.label,
    required this.fill,
  });

  final String value;
  final String label;
  final double fill;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      radius: AppRadius.lg,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.headlineSmall?.copyWith(fontSize: 21),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              height: 4,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: AppColors.deep.withValues(alpha: 0.16),
                  ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: fill.clamp(0.0, 1.0),
                    child: const ColoredBox(color: AppColors.deep),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label.toUpperCase(),
            style: text.labelSmall?.copyWith(
              color: ink3On(context),
              fontSize: 10,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

class _WhereToFind extends ConsumerWidget {
  const _WhereToFind({required this.speciesId});

  final String speciesId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pointsAsync = ref.watch(speciesHeatmapProvider(speciesId));
    final text = Theme.of(context).textTheme;

    return AppCard(
      radius: AppRadius.lg,
      padding: const EdgeInsets.all(12),
      onTap: () => _openWhereSheet(context, speciesId),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFFD3ECF4),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Stack(
              children: [
                Positioned(
                  left: 14,
                  top: 24,
                  child: _Dot(size: 26, alpha: 0.25),
                ),
                Positioned(
                  left: 36,
                  top: 12,
                  child: _Dot(size: 17, alpha: 0.4),
                ),
                Positioned(
                  left: 38,
                  top: 32,
                  child: _Dot(size: 11, alpha: 0.6),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Where to find it', style: text.titleSmall),
                const SizedBox(height: 2),
                pointsAsync.when(
                  data: (points) {
                    if (points.isEmpty) {
                      return Text(
                        'No community sightings on the map yet',
                        style: text.bodySmall?.copyWith(
                          color: ink2On(context),
                        ),
                      );
                    }
                    final sightings = points.fold<int>(
                      0,
                      (sum, p) => sum + p.sightingCount,
                    );
                    return Text(
                      '${points.length} ${points.length == 1 ? 'site' : 'sites'} · '
                      '${sightings.humanizedCount()} ${sightings == 1 ? 'sighting' : 'sightings'} on the map',
                      style: text.bodySmall?.copyWith(color: ink2On(context)),
                    );
                  },
                  loading: () => Text(
                    'Reading the map…',
                    style: text.bodySmall?.copyWith(color: ink3On(context)),
                  ),
                  error: (_, __) => Text(
                    'Sightings unavailable offline',
                    style: text.bodySmall?.copyWith(color: ink3On(context)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Recent sightings of one species, newest first, for the where-to-find sheet.
final _speciesSightingsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
        (ref, speciesId) async {
  final client = ref.watch(supabaseClientProvider);
  final rows = await client
      .from('sightings')
      .select('id, observed_at, count, dive_site_id, dive_sites(name)')
      .eq('species_id', speciesId)
      .order('observed_at', ascending: false, nullsFirst: true)
      .limit(20);
  return (rows as List).cast<Map<String, dynamic>>();
});

void _openWhereSheet(BuildContext context, String speciesId) {
  showSpringBottomSheet<void>(
    context: context,
    builder: (_) => _WhereSheet(speciesId: speciesId),
  );
}

/// Where one species has been seen: the sites on the map, then the recent
/// sightings - both lead to the site page, so "where do I dive it?" has an
/// answer you can act on.
class _WhereSheet extends ConsumerWidget {
  const _WhereSheet({required this.speciesId});

  final String speciesId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pointsAsync = ref.watch(speciesHeatmapProvider(speciesId));
    final sightingsAsync = ref.watch(_speciesSightingsProvider(speciesId));

    Widget quiet(String message) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            message,
            style: TextStyle(
              fontSize: 13,
              color: ink3On(context),
            ),
          ),
        );

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4.5,
                decoration: BoxDecoration(
                  color: ruleOn(context),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Kicker('Community map'),
            const SizedBox(height: 8),
            Text(
              'Where to find it',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: inkOn(context),
              ),
            ),
            const SizedBox(height: 18),
            const SectionTitle('Sites with sightings'),
            const SizedBox(height: 8),
            ...pointsAsync.when(
              data: (points) => [
                if (points.isEmpty)
                  quiet('No sites with recorded sightings yet.')
                else
                  for (final p in points.take(8))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          context.push('/dive-sites/${p.siteId}');
                        },
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: inkOn(context),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            AppBadge(
                              label: '${p.sightingCount}',
                              icon: Icons.visibility_outlined,
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.chevron_right,
                              size: 16,
                              color: ink3On(context),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
              loading: () => [quiet('Reading the map…')],
              error: (_, __) => [quiet('Sites unavailable offline.')],
            ),
            const SizedBox(height: 14),
            const SectionTitle('Recent sightings'),
            const SizedBox(height: 8),
            ...sightingsAsync.when(
              data: (rows) => [
                if (rows.isEmpty)
                  quiet('No sightings recorded yet.')
                else
                  for (final row in rows.take(8)) _SightingRow(row: row),
              ],
              loading: () => [quiet('Loading sightings…')],
              error: (_, __) => [
                quiet('Sightings unavailable offline.'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SightingRow extends StatelessWidget {
  const _SightingRow({required this.row});

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final site = row['dive_sites'] as Map<String, dynamic>?;
    final siteId = row['dive_site_id'] as String?;
    final raw = DateTime.tryParse(row['observed_at'] as String? ?? '');
    final date = raw == null
        ? null
        : '${raw.day.toString().padLeft(2, '0')}/'
            '${raw.month.toString().padLeft(2, '0')}/${raw.year}';
    final count = (row['count'] as num?)?.toInt() ?? 1;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onTap: siteId == null
            ? null
            : () {
                Navigator.of(context).pop();
                context.push('/dive-sites/$siteId');
              },
        child: Row(
          children: [
            Icon(
              Icons.visibility_outlined,
              size: 18,
              color: Theme.of(context).colorScheme.secondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    site?['name'] as String? ?? 'Site not specified',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: inkOn(context),
                    ),
                  ),
                  if (date != null)
                    Text(
                      date,
                      style: TextStyle(
                        fontSize: 12,
                        color: ink2On(context),
                      ),
                    ),
                ],
              ),
            ),
            if (count > 1) AppBadge(label: '×$count'),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.size, required this.alpha});

  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.deep.withValues(alpha: alpha),
      ),
    );
  }
}

class _Taxonomy extends StatelessWidget {
  const _Taxonomy({required this.species});

  final Species species;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      if (species.kingdom.isUsable) ('Kingdom', species.kingdom!),
      if (species.phylum.isUsable) ('Phylum', species.phylum!),
      if (species.className.isUsable) ('Class', species.className!),
      if (species.orderName.isUsable) ('Order', species.orderName!),
      if (species.family != null) ('Family', species.family!),
      if (species.genus.isUsable) ('Genus', species.genus!),
      ('Scientific name', species.scientificName),
    ];
    if (rows.length <= 1) return const SizedBox.shrink();

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        title: Text(
          'TAXONOMY',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: ink3On(context),
                letterSpacing: 1.2,
              ),
        ),
        iconColor: ink2On(context),
        collapsedIconColor: ink3On(context),
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 108,
                    child: Text(
                      row.$1.toUpperCase(),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: ink3On(context),
                            letterSpacing: 0.8,
                          ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      row.$2,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _About extends StatelessWidget {
  const _About({required this.description});

  final String description;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: AppRadius.lg,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ABOUT',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: ink3On(context),
                  letterSpacing: 1.2,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style:
                Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.55),
          ),
        ],
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.speciesId});

  final String speciesId;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            AppIconButton(
              icon: Icons.photo_camera_outlined,
              tooltip: 'Identify from a photo',
              size: 54,
              onTap: () => context.push(
                '/species/identify?q=${Uri.encodeComponent(speciesId)}',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppCta(
                label: 'Report sighting',
                onTap: () =>
                    context.push('/sightings/add?speciesId=$speciesId'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
