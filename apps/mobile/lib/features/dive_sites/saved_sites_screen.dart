import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/settings/saved_sites.dart';
import '../../core/settings/units.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import 'dive_sites_providers.dart';

class SavedSitesScreen extends ConsumerWidget {
  const SavedSitesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedSitesProvider);
    final sitesAsync = ref.watch(diveSitesProvider);
    final units = ref.watch(unitsProvider);

    return AppScaffold(
      title: 'Saved sites',
      body: AsyncValueWidget(
        value: sitesAsync,
        data: (sites) {
          final list = sites.where((site) => saved.contains(site.id)).toList();
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.bookmark_border,
              title: 'No saved sites',
              subtitle:
                  'Open a dive site and tap the bookmark\nto keep it here for later.',
              actionLabel: 'Explore the map',
              onAction: () => context.go('/map'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.only(bottom: AppSpacing.xl),
            itemCount: list.length,
            itemBuilder: (context, index) {
              final site = list[index];
              return _SavedSiteRow(
                name: site.name,
                subtitle:
                    '${site.region ?? site.countryCode} · ${units.depthRange(site.depthMin, site.depthMax)}',
                onOpen: () => context.push('/dive-sites/${site.id}'),
                onRemove: () =>
                    ref.read(savedSitesProvider.notifier).toggle(site.id),
              );
            },
          );
        },
      ),
    );
  }
}

class _SavedSiteRow extends StatelessWidget {
  const _SavedSiteRow({
    required this.name,
    required this.subtitle,
    required this.onOpen,
    required this.onRemove,
  });

  final String name;
  final String subtitle;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outline)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove from saved sites',
                icon: const Icon(Icons.bookmark),
                color: scheme.primary,
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
