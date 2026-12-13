import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_theme.dart';
import 'empty_state.dart';

class AsyncValueWidget<T> extends StatelessWidget {
  const AsyncValueWidget({
    super.key,
    required this.value,
    required this.data,
    this.loading,
    this.error,
    this.empty,
    this.isEmpty,
    this.onRetry,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final Widget? loading;
  final Widget Function(Object error, StackTrace stack)? error;
  final Widget? empty;
  final bool Function(T data)? isEmpty;

  /// Shown as a "Try again" action in the default error state. Callers pass a
  /// provider refresh (e.g. `() => ref.invalidate(p)`).
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final child = value.when(
      loading: () =>
          loading ??
          Center(
            child: CircularProgressIndicator(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
      error: (err, stack) =>
          error?.call(err, stack) ??
          Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.cloud_off_outlined,
                    size: 48,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    "Couldn't load this",
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Check your connection and try again.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  // The raw exception helps a developer, never the diver.
                  if (kDebugMode) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      err.toString(),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                  if (onRetry != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    OutlinedButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try again'),
                    ),
                  ],
                ],
              ),
            ),
          ),
      data: (d) {
        if (isEmpty != null && isEmpty!(d)) {
          return empty ??
              const EmptyState(
                icon: Icons.inbox_outlined,
                title: 'Nothing here yet',
                subtitle: 'When there is something to show, it will appear here.',
              );
        }
        return data(d);
      },
    );

    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;

    // Content fades in when the state changes, so a finished load never snaps.
    // The key is the phase, not the payload: a refresh that keeps showing data
    // must not re-fade. No crossfade on purpose - it would keep two scrollables
    // alive for a moment, and both would attach to the primary controller.
    return TweenAnimationBuilder<double>(
      key: ValueKey(_phase),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: AppCurves.standard,
      builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
      child: child,
    );
  }

  /// Which of the four states is on screen. Data refreshes keep the key, so
  /// only a real state change animates.
  String get _phase => value.when(
        loading: () => 'loading',
        error: (_, __) => 'error',
        data: (d) => isEmpty != null && isEmpty!(d) ? 'empty' : 'data',
      );
}
