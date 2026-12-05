import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import 'dead_letter_providers.dart';

/// Banner shown at the top of the Settings screen whenever the local
/// sync queue has parked items (failed-permanently). Tapping the
/// banner opens a dialog with the full list and Retry / Dismiss
/// actions.
class DeadLetterBanner extends ConsumerWidget {
  const DeadLetterBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(deadLetterProvider);
    if (items.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: Material(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: () => _showDialog(context, ref),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.sm + 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(
                color: scheme.error.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  color: scheme.onErrorContainer,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    items.length == 1
                        ? '1 item could not be synced — tap to view'
                        : '${items.length} items could not be synced — tap to view',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onErrorContainer,
                        ),
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: scheme.onErrorContainer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDialog(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return Consumer(
          builder: (ctx, ref, _) {
            final items = ref.watch(deadLetterProvider);
            final notifier = ref.read(deadLetterProvider.notifier);
            return AlertDialog(
              backgroundColor:
                  Theme.of(ctx).colorScheme.surfaceContainerHighest,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.xl),
              ),
              title: const Text('Unsynced items'),
              content: SizedBox(
                width: double.maxFinite,
                child: items.isEmpty
                    ? const Text('No parked items.')
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(),
                        itemBuilder: (_, i) {
                          final item = items[i];
                          return ListTile(
                            leading: const Icon(Icons.error_outline),
                            title: Text(item.type.name),
                            subtitle: Text(
                              DateFormat.yMMMd().add_jm().format(item.createdAt),
                            ),
                          );
                        },
                      ),
              ),
              actions: [
                TextButton(
                  onPressed: items.isEmpty
                      ? null
                      : () async {
                          await notifier.dismissAll();
                        },
                  child: const Text('Dismiss all'),
                ),
                FilledButton.icon(
                  onPressed: items.isEmpty
                      ? null
                      : () async {
                          Navigator.of(ctx).pop();
                          await notifier.retryAll();
                        },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry all'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
