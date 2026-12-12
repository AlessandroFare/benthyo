import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/models/species.dart';
import '../../core/settings/units.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ocean_tag.dart';
import '../../core/widgets/species_thumb.dart';
import '../../core/widgets/ui_kit.dart';
import 'species_api_repository.dart';
import 'species_identify_providers.dart';
import 'species_providers.dart';

class SpeciesIdentifyScreen extends ConsumerStatefulWidget {
  const SpeciesIdentifyScreen({
    super.key,
    this.initialQuery = '',
    this.imagePath,
  });

  final String initialQuery;
  final String? imagePath;

  @override
  ConsumerState<SpeciesIdentifyScreen> createState() =>
      _SpeciesIdentifyScreenState();
}

class _SpeciesIdentifyScreenState extends ConsumerState<SpeciesIdentifyScreen> {
  late String _query;
  int _matchIndex = 0;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery;
  }

  bool get _isPhotoMode =>
      widget.imagePath != null && widget.imagePath!.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    if (_isPhotoMode) {
      final consent = ref.watch(photoIdentifyConsentProvider);
      if (consent != true) {
        return Scaffold(
          body: Column(
            children: [
              _IdentifyHeader(title: 'Photo matches', onBack: () => Navigator.of(context).maybePop()),
              Expanded(
                child: consent == null
                    ? const Center(child: CircularProgressIndicator())
                    : _PhotoConsent(
                        onAccept: () =>
                            ref.read(photoIdentifyConsentProvider.notifier).grant(),
                        onCancel: () => Navigator.of(context).maybePop(),
                      ),
              ),
            ],
          ),
        );
      }
      final photoAsync =
          ref.watch(speciesPhotoIdentifyProvider(widget.imagePath!));
      return Scaffold(
        body: Column(
          children: [
            _IdentifyHeader(title: 'Photo matches', onBack: () => Navigator.of(context).maybePop()),
            Expanded(
              child: AsyncValueWidget(
                value: photoAsync,
                loading: const _IdentifySkeleton(),
                onRetry: () => ref
                    .invalidate(speciesPhotoIdentifyProvider(widget.imagePath!)),
                data: (result) {
                  if (result.matches.isNotEmpty) {
                    return _SpeciesMatchView(
                      matches: result.matches,
                      units: ref.watch(unitsProvider),
                      heroImageUrl: result.imageUrl,
                      matchIndex: _matchIndex,
                      ai: result.ai,
                      created: result.created,
                      onMatchIndexChanged: (index) =>
                          setState(() => _matchIndex = index),
                    );
                  }
                  if (result.inatResults.isNotEmpty) {
                    return _InatMatchView(
                      results: result.inatResults,
                      heroImageUrl: result.imageUrl,
                      matchIndex: _matchIndex,
                      ai: result.ai,
                      onMatchIndexChanged: (index) =>
                          setState(() => _matchIndex = index),
                    );
                  }
                  return _EmptyPhotoResult(
                    imageUrl: result.imageUrl,
                    ai: result.ai,
                  );
                },
              ),
            ),
          ],
        ),
      );
    }

    final matchesAsync = ref.watch(speciesSearchProvider(_query));

    return Scaffold(
      body: Column(
        children: [
          _IdentifyHeader(title: 'Best matches', onBack: () => Navigator.of(context).maybePop()),
          Expanded(
            child: AsyncValueWidget(
              value: matchesAsync,
              loading: const _IdentifySkeleton(),
              isEmpty: (matches) => matches.isEmpty,
              empty: const EmptyState(
                icon: Icons.search_off_outlined,
                title: 'No matches found',
                subtitle: 'Try a different common or scientific name.',
              ),
              data: (matches) => _SpeciesMatchView(
                matches: matches,
                units: ref.watch(unitsProvider),
                matchIndex: _matchIndex,
                onMatchIndexChanged: (index) =>
                    setState(() => _matchIndex = index),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The shared header of the identify flow: back control over the kicker/title.
class _IdentifyHeader extends StatelessWidget {
  const _IdentifyHeader({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          MediaQuery.paddingOf(context).top + 12,
          16,
          8,
        ),
        child: PageHeader(
          kicker: 'Identify',
          title: title,
          onBack: onBack,
        ),
      );
}

class _PhotoConsent extends StatelessWidget {
  const _PhotoConsent({required this.onAccept, required this.onCancel});

  final VoidCallback onAccept;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        BottomPadding.of(context, minimum: AppSpacing.xl),
      ),
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Kicker('Third-party AI', color: AppColors.signal),
              const SizedBox(height: 8),
              Text(
                'Send this photo for identification?',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  height: 1.05,
                  color: inkOn(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'To suggest a species, Benthyo uploads this photo and sends it '
                'to Groq (AI vision) and iNaturalist. Both are third parties '
                'outside Benthyo. The result is a suggestion, not a confirmed '
                'identification.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: ink2On(context),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Only send a photo you have the right to share. Avoid sending '
                'other people\'s faces unless they agreed.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: ink3On(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCta(
          label: 'Send photo and identify',
          onTap: onAccept,
        ),
        const SizedBox(height: 10),
        AppGhostButton(
          label: 'Cancel',
          onTap: onCancel,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Asked once per device.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: ink3On(context),
          ),
        ),
      ],
    );
  }
}

class _SpeciesMatchView extends StatelessWidget {
  const _SpeciesMatchView({
    required this.matches,
    required this.units,
    required this.matchIndex,
    required this.onMatchIndexChanged,
    this.heroImageUrl,
    this.ai,
    this.created = false,
  });

  final List<Species> matches;
  final Units units;
  final int matchIndex;
  final ValueChanged<int> onMatchIndexChanged;
  final String? heroImageUrl;
  final AiVisionProposal? ai;
  final bool created;

  @override
  Widget build(BuildContext context) {
    final species = matches[matchIndex.clamp(0, matches.length - 1).toInt()];
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final depthLabel = species.minDepthM != null
        ? units.depthRange(
            species.minDepthM!,
            species.maxDepthM ?? species.minDepthM!,
          )
        : null;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md).copyWith(
              bottom: BottomPadding.of(context, minimum: AppSpacing.md),
            ),
            children: [
              if (ai != null) ...[
                _AiBanner(ai: ai!, created: created),
                const SizedBox(height: AppSpacing.md),
              ],
              _MatchBars(
                count: matches.length > 5 ? 5 : matches.length,
                activeIndex: matchIndex,
              ),
              const SizedBox(height: AppSpacing.md),
              _HeroImage(imageUrl: heroImageUrl ?? species.displayImageUrl),
              const SizedBox(height: AppSpacing.md),
              Text(
                species.displayName(),
                style: textTheme.headlineMedium,
              ),
              const SizedBox(height: 2),
              Text(
                species.family ?? 'Marine species',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OceanTagRow(
                tags: [
                  if (species.family != null) OceanTag(label: species.family!),
                  if (species.conservationStatus != null)
                    OceanTag(
                      label: 'IUCN ${species.conservationStatus!.dbValue}',
                      color: scheme.error.withValues(alpha: 0.08),
                      textColor: scheme.error,
                    ),
                  if (depthLabel != null) OceanTag(label: depthLabel),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              _ChartSection(
                title: 'Taxonomy',
                child: Column(
                  children: [
                    if (species.genus != null)
                      _TaxonomyRow('Genus', species.genus!),
                    _TaxonomyRow(
                      'Scientific name',
                      species.scientificName,
                    ),
                    if (species.commonName != null)
                      _TaxonomyRow('Common name', species.commonName!),
                  ],
                ),
              ),
              if (species.description?.trim().isNotEmpty ?? false) ...[
                const SizedBox(height: AppSpacing.lg),
                _ChartSection(
                  title: 'Description',
                  child: Text(
                    species.description!,
                    style: textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                ),
              ],
              if (matches.length > 1) ...[
                const SizedBox(height: AppSpacing.lg),
                _ChartSection(
                  title: 'Other matches',
                  child: Column(
                    children: matches.asMap().entries.map((entry) {
                      return _OtherMatchRow(
                        imageUrl: entry.value.imageUrl,
                        title: entry.value.displayName(),
                        subtitle: entry.value.scientificName,
                        selected: entry.key == matchIndex,
                        onTap: () => onMatchIndexChanged(entry.key),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ],
          ),
        ),
        _BottomActions(
          onRetake: () => context.pop(),
          onDetails: () => context.push('/species/${species.id}'),
          onAddToLifeList: () {
            final params = <String, String>{
              'speciesId': species.id,
              if (heroImageUrl != null)
                'photoUrl': Uri.encodeComponent(heroImageUrl!),
            };
            final q =
                params.entries.map((e) => '${e.key}=${e.value}').join('&');
            context.push('/sightings/add?$q');
          },
        ),
      ],
    );
  }
}

class _InatMatchView extends StatelessWidget {
  const _InatMatchView({
    required this.results,
    required this.matchIndex,
    required this.onMatchIndexChanged,
    this.heroImageUrl,
    this.ai,
  });

  final List<InatIdentification> results;
  final int matchIndex;
  final ValueChanged<int> onMatchIndexChanged;
  final String? heroImageUrl;
  final AiVisionProposal? ai;

  @override
  Widget build(BuildContext context) {
    final hit = results[matchIndex.clamp(0, results.length - 1).toInt()];
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md).copyWith(
              bottom: BottomPadding.of(context, minimum: AppSpacing.md),
            ),
            children: [
              if (ai != null) ...[
                _AiBanner(ai: ai!, created: false),
                const SizedBox(height: AppSpacing.md),
              ],
              _MatchBars(
                count: results.length > 5 ? 5 : results.length,
                activeIndex: matchIndex,
              ),
              const SizedBox(height: AppSpacing.md),
              _HeroImage(imageUrl: heroImageUrl),
              const SizedBox(height: AppSpacing.md),
              Text(
                hit.commonName ?? hit.scientificName,
                style: textTheme.headlineMedium,
              ),
              if (hit.commonName != null)
                Text(
                  hit.scientificName,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              OceanTagRow(
                tags: [
                  const OceanTag(label: 'iNaturalist AI'),
                  OceanTag(
                    label: '${(hit.confidence * 100).round()}% confidence',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              _ChartSection(
                title: 'Not in Benthyo yet',
                child: Text(
                  'This species is not in our catalog yet. You can still log '
                  'a sighting manually or suggest it to your operator.',
                  style: textTheme.bodyMedium?.copyWith(height: 1.5),
                ),
              ),
            ],
          ),
        ),
        _BottomActions(
          onRetake: () => context.pop(),
          onDetails: () {},
          onAddToLifeList: () => context.push('/sightings/add'),
          detailsEnabled: false,
        ),
      ],
    );
  }
}

class _EmptyPhotoResult extends StatelessWidget {
  const _EmptyPhotoResult({this.imageUrl, this.ai});

  final String? imageUrl;
  final AiVisionProposal? ai;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md).copyWith(
        bottom: BottomPadding.of(context, minimum: AppSpacing.md),
      ),
      child: Column(
        children: [
          if (imageUrl != null) _HeroImage(imageUrl: imageUrl, height: 180),
          const SizedBox(height: AppSpacing.lg),
          if (ai != null) ...[
            _AiBanner(ai: ai!, created: false),
            const SizedBox(height: AppSpacing.lg),
          ] else
            Text(
              'No species matches for this photo',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => context.pop(),
              child: const Text('Try another photo'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner that surfaces the AI vision proposal above the catalog matches.
class _AiBanner extends StatelessWidget {
  const _AiBanner({required this.ai, required this.created});

  final AiVisionProposal ai;
  final bool created;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final confidencePct = (ai.confidence * 100).round();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'AI IDENTIFICATION',
                style: textTheme.labelMedium?.copyWith(
                  color: scheme.onSecondaryContainer,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Text(
                '$confidencePct%',
                style: textTheme.labelMedium?.copyWith(
                  color: scheme.onSecondaryContainer,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            ai.displayName(locale: locale),
            style: textTheme.titleLarge?.copyWith(
              color: scheme.onSecondaryContainer,
            ),
          ),
          if (ai.scientificName != null)
            Text(
              ai.scientificName!,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSecondaryContainer,
                fontStyle: FontStyle.italic,
              ),
            ),
          if (ai.rationale != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              ai.rationale!,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSecondaryContainer,
                height: 1.5,
              ),
            ),
          ],
          if (created) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  Icons.check,
                  size: 14,
                  color: scheme.onSecondaryContainer,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Added to the Benthyo catalog — details will improve soon.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Loading shape of the match view below: the 240dp hero and the title/tag
/// lines it resolves into, so a slow photo identify shows the page's form
/// instead of the bare spinner.
class _IdentifySkeleton extends StatelessWidget {
  const _IdentifySkeleton();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    BoxDecoration block(double radius) => BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(radius),
        );

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md).copyWith(
        bottom: BottomPadding.of(context, minimum: AppSpacing.md),
      ),
      children: [
        AppSkeleton(
          enabled: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(height: 240, decoration: block(AppRadius.sm)),
              const SizedBox(height: AppSpacing.md),
              Container(
                height: 28,
                width: 180,
                decoration: block(AppRadius.sm),
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                height: 16,
                width: 130,
                decoration: block(AppRadius.sm),
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                height: 28,
                width: 220,
                decoration: block(AppRadius.sm),
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(height: 120, decoration: block(AppRadius.lg)),
            ],
          ),
        ),
      ],
    );
  }
}

class _MatchBars extends StatelessWidget {
  const _MatchBars({required this.count, required this.activeIndex});

  final int count;
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        count,
        (index) => Container(
          width: index == activeIndex ? 18 : 8,
          height: 2,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          color: index == activeIndex ? scheme.onSurface : scheme.outline,
        ),
      ),
    );
  }
}

class _HeroImage extends StatelessWidget {
  const _HeroImage({this.imageUrl, this.height = 240});

  final String? imageUrl;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: imageUrl != null
          ? CachedNetworkImage(
              imageUrl: imageUrl!,
              height: height,
              width: double.infinity,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(
                height: height,
                color: scheme.surfaceContainerHighest,
              ),
              errorWidget: (_, __, ___) => Container(
                height: height,
                color: scheme.surfaceContainerHighest,
                child: Icon(
                  Icons.image_not_supported_outlined,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            )
          : Container(
              height: height,
              color: scheme.surfaceContainerHighest,
              child: Icon(
                Icons.image_outlined,
                size: 48,
                color: scheme.onSurfaceVariant,
              ),
            ),
    );
  }
}

class _OtherMatchRow extends StatelessWidget {
  const _OtherMatchRow({
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String? imageUrl;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: selected ? scheme.secondaryContainer : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outline)),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: imageUrl != null
                      ? CachedNetworkImage(
                          imageUrl: imageUrl!,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            color: scheme.surfaceContainerHighest,
                          ),
                          errorWidget: (_, __, ___) => const SpeciesThumb(
                            width: 40,
                            height: 40,
                          ),
                        )
                      : const SpeciesThumb(width: 40, height: 40),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.bodyMedium),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(
                  Icons.check,
                  size: 18,
                  color: scheme.onSurface,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChartSection extends StatelessWidget {
  const _ChartSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Kicker(title),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _TaxonomyRow extends StatelessWidget {
  const _TaxonomyRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    letterSpacing: 1,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomActions extends StatelessWidget {
  const _BottomActions({
    required this.onRetake,
    required this.onDetails,
    required this.onAddToLifeList,
    this.detailsEnabled = true,
  });

  final VoidCallback onRetake;
  final VoidCallback onDetails;
  final VoidCallback onAddToLifeList;
  final bool detailsEnabled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              _SquareAction(
                icon: Icons.photo_camera_outlined,
                tooltip: 'Try another photo',
                onPressed: onRetake,
              ),
              const SizedBox(width: AppSpacing.sm),
              _SquareAction(
                icon: Icons.open_in_new,
                tooltip: 'Open species details',
                onPressed: detailsEnabled ? onDetails : null,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppCta(
                  label: 'Add to life list',
                  onTap: onAddToLifeList,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SquareAction extends StatelessWidget {
  const _SquareAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 48,
        height: 48,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
          ),
          onPressed: onPressed,
          child: Icon(icon, size: 20),
        ),
      ),
    );
  }
}
