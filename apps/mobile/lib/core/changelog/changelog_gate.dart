import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../router/app_router.dart';
import '../theme/app_theme.dart';
import 'changelog.dart';

const _lastSeenKey = 'last_seen_version';

/// Resolves what to show once per process. Null means "nothing to show".
final changelogProvider = FutureProvider<List<String>?>((ref) async {
  final current = (await PackageInfo.fromPlatform()).version;
  final prefs = await SharedPreferences.getInstance();
  final lastSeen = prefs.getString(_lastSeenKey);

  // First install: nothing to catch up on. Save and never show.
  if (lastSeen == null) {
    await prefs.setString(_lastSeenKey, current);
    return null;
  }
  if (lastSeen == current) return null;

  final changes = unseenChanges(lastSeen: lastSeen, current: current);
  if (changes.isEmpty) {
    await prefs.setString(_lastSeenKey, current);
    return null;
  }
  return changes;
});

/// Shows the unseen changelog once, after the first frame, above the router.
class ChangelogGate extends ConsumerStatefulWidget {
  const ChangelogGate({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  ConsumerState<ChangelogGate> createState() => _ChangelogGateState();
}

class _ChangelogGateState extends ConsumerState<ChangelogGate> {
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShow());
  }

  Future<void> _maybeShow() async {
    final changes = await ref.read(changelogProvider.future);
    if (!mounted || changes == null || changes.isEmpty) return;
    final current = (await PackageInfo.fromPlatform()).version;
    final prefs = await SharedPreferences.getInstance();
    // Mark seen as soon as it is on screen; a killed app still saw it.
    await prefs.setString(_lastSeenKey, current);
    if (!mounted) return;
    final context = rootNavigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("What's new", style: textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.md),
                for (final change in changes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('—  '),
                        Expanded(
                          child: Text(change, style: textTheme.bodyMedium),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Got it'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}