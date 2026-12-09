import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/enums.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/num_x.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../discovery_providers.dart';

class BuddyFinderSection extends ConsumerWidget {
  const BuddyFinderSection({super.key, required this.siteId});

  final String siteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diversAsync = ref.watch(recentDiversAtSiteProvider(siteId));
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Buddy finder', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Divers who logged here in the last 90 days (opt-in only).',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AsyncValueWidget(
              value: diversAsync,
              isEmpty: (list) => list.isEmpty,
              empty: Text(
                'No recent divers visible at this site yet.',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              data: (divers) => Column(
                children: divers.map((d) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: scheme.outline),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius:
                                BorderRadius.circular(AppRadius.sm),
                            border: Border.all(color: scheme.outline),
                            image: d.avatarUrl != null
                                ? DecorationImage(
                                    image: CachedNetworkImageProvider(d.avatarUrl!),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: d.avatarUrl == null
                              ? Text(
                                  d.username.isNotEmpty
                                      ? d.username[0].toUpperCase()
                                      : '?',
                                  style: textTheme.titleMedium,
                                )
                              : null,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                d.displayName(),
                                style: textTheme.bodyMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '@${d.username} · ${d.certLevel.label} · '
                                '${d.diveCount.humanizedCount()} dives',
                                style: textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.chat_bubble_outline,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                          tooltip: 'Message',
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              context.push('/messages/${d.userId}'),
                        ),
                        Text(
                          '${d.lastDiveDate.year}-'
                          '${d.lastDiveDate.month.toString().padLeft(2, '0')}-'
                          '${d.lastDiveDate.day.toString().padLeft(2, '0')}',
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
