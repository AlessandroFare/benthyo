import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_value_widget.dart';

final conservationAlertsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  // Optional API section: alerts are a nice-to-have, so an unreachable service
  // hides the section instead of turning the logbook into an error page.
  try {
    final token =
        ref.watch(supabaseClientProvider).auth.currentSession?.accessToken;
    if (token == null) return [];

    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/users/me/conservation-alerts'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode != 200) return [];

    final body = jsonDecode(res.body);
    if (body is List) {
      return body.cast<Map<String, dynamic>>();
    }
  } catch (_) {
    // Unreachable service or a non-JSON body: the same as no alerts.
  }
  return [];
});

class ConservationAlertsSection extends ConsumerWidget {
  const ConservationAlertsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alertsAsync = ref.watch(conservationAlertsProvider);

    return AsyncValueWidget(
      value: alertsAsync,
      isEmpty: (items) => items.isEmpty,
      empty: const SizedBox.shrink(),
      data: (alerts) {
        final scheme = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;

        return Container(
          margin: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: scheme.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm + 4,
                  AppSpacing.md,
                  AppSpacing.sm + 4,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_outlined,
                      size: 16,
                      color: scheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'CONSERVATION ALERTS',
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              for (final a in alerts.take(3)) ...[
                Divider(height: 1, color: scheme.outline),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm + 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a['common_name'] as String? ??
                            a['scientific_name'] as String? ??
                            'Species',
                        style: textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if ((a['conservation_status'] as String?)
                                  ?.isNotEmpty ==
                              true)
                            a['conservation_status'] as String,
                          if ((a['site_name'] as String?)?.isNotEmpty == true)
                            a['site_name'] as String
                          else
                            'Nearby',
                        ].join(' · '),
                        style: textTheme.labelSmall?.copyWith(
                          color: scheme.onSecondaryContainer
                              .withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
