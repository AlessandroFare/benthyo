import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/api_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/num_x.dart';
import '../../../core/widgets/async_value_widget.dart';

final prepCardProvider =
    FutureProvider.family<Map<String, dynamic>?, String>((ref, siteId) async {
  // Optional API section: the site page must read fine without it, so an
  // unreachable prep-card service is a silent no-op rather than an error state.
  try {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/public/sites/$siteId/prep-card'),
    );
    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return body['data'] as Map<String, dynamic>? ?? body;
  } catch (_) {
    return null;
  }
});

class PrepCardSection extends ConsumerWidget {
  const PrepCardSection({super.key, required this.siteId, this.siteSlug});

  final String siteId;
  final String? siteSlug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prepAsync = ref.watch(prepCardProvider(siteSlug ?? siteId));

    return AsyncValueWidget(
      value: prepAsync,
      // Secondary content on a page that already has the site: an endless
      // spinner here reads as a broken page. Nothing until it arrives.
      loading: const SizedBox.shrink(),
      data: (prep) {
        if (prep == null) return const SizedBox.shrink();
        final site = prep['site'] as Map<String, dynamic>? ?? {};
        final reviews = prep['recent_reviews'] as List<dynamic>? ?? [];
        final species = prep['recent_species'] as List<dynamic>? ?? [];
        final scheme = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pre-dive prep', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${(site['total_dives'] as num? ?? 0).humanizedCount()} logged dives · '
                  '${(site['total_species'] as num? ?? 0).humanizedCount()} species observed',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (reviews.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text('Recent reviews', style: textTheme.labelLarge),
                  ...reviews.take(3).map((r) {
                    final review = r as Map<String, dynamic>;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: scheme.outline),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            review['body'] as String? ?? 'No notes',
                            style: textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${review['username']} · ${review['rating']}/5',
                            style: textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
                if (species.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text('Spotted recently', style: textTheme.labelLarge),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: species.take(6).map((s) {
                      final sp = s as Map<String, dynamic>;
                      return Chip(
                        label: Text(
                          sp['common_name'] as String? ??
                              sp['scientific_name'] as String? ??
                              '?',
                          style: textTheme.labelSmall,
                        ),
                        visualDensity: VisualDensity.compact,
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () async {
                    final slug = siteSlug ?? siteId;
                    final uri = Uri.parse(
                      '${ApiConfig.webBaseUrl}/embed/site/$slug/prep',
                    );
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Share prep card'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
