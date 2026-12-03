import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../dive_sites_providers.dart';

/// The briefing a centre writes for a site: how to get in, how to get out,
/// where to moor and what to watch for. Nothing is drawn when the site has no
/// briefing yet, rather than an empty card on every page.
class SiteBriefingCard extends ConsumerWidget {
  const SiteBriefingCard({super.key, required this.siteId});

  final String siteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final briefing = ref.watch(siteBriefingProvider(siteId)).valueOrNull;
    if (briefing == null || !briefing.hasText) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'BRIEFING',
          style: textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: scheme.outline),
          ),
          child: Column(
            children: [
              if (briefing.entryNotes?.isNotEmpty ?? false)
                _Row(icon: Icons.login, label: 'Entry', body: briefing.entryNotes!),
              if (briefing.exitNotes?.isNotEmpty ?? false)
                _Row(icon: Icons.logout, label: 'Exit', body: briefing.exitNotes!),
              if (briefing.mooringNotes?.isNotEmpty ?? false)
                _Row(
                  icon: Icons.anchor,
                  label: 'Mooring',
                  body: briefing.mooringNotes!,
                ),
              if (briefing.hazards?.isNotEmpty ?? false)
                _Row(
                  icon: Icons.warning_amber_rounded,
                  label: 'Watch for',
                  body: briefing.hazards!,
                  last: true,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.body,
    this.last = false,
  });

  final IconData icon;
  final String label;
  final String body;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(body, style: textTheme.bodyMedium?.copyWith(height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}