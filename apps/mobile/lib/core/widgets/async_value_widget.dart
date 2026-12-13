import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_theme.dart';
import 'empty_state.dart';

class AsyncValueWidget<T> extends StatefulWidget {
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
  State<AsyncValueWidget<T>> createState() => _AsyncValueWidgetState<T>();
}

class _AsyncValueWidgetState<T> extends State<AsyncValueWidget<T>> {
  // The default spinner only: a fast (cached) load must not flash it, and
  // once shown it stays long enough to read as intentional. A caller-provided
  // `loading` (a typed skeleton) bypasses both timers and shows at once.
  static const _spinnerDelay = Duration(milliseconds: 300);
  static const _minSpinnerDisplay = Duration(milliseconds: 500);

  Timer? _delayTimer;
  Timer? _holdTimer;
  bool _showSpinner = false;
  bool _holdingSpinner = false;
  DateTime? _spinShownAt;

  bool get _isDefaultLoading =>
      widget.loading == null &&
      widget.value.when(
        loading: () => true,
        error: (_, __) => false,
        data: (_) => false,
      );

  @override
  void initState() {
    super.initState();
    if (_isDefaultLoading) _armDelay();
  }

  @override
  void didUpdateWidget(covariant AsyncValueWidget<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSpinner();
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _holdTimer?.cancel();
    super.dispose();
  }

  void _armDelay() {
    _delayTimer = Timer(_spinnerDelay, () {
      _delayTimer = null;
      if (!mounted) return;
      setState(() {
        _showSpinner = true;
        _spinShownAt = DateTime.now();
      });
    });
  }

  void _syncSpinner() {
    if (widget.loading != null) {
      // A typed skeleton owns the loading state: no spinner timers at all.
      _delayTimer?.cancel();
      _delayTimer = null;
      _holdTimer?.cancel();
      _holdTimer = null;
      _showSpinner = false;
      _holdingSpinner = false;
      _spinShownAt = null;
      return;
    }
    if (_isDefaultLoading) {
      _holdTimer?.cancel();
      _holdTimer = null;
      _holdingSpinner = false;
      if (!_showSpinner && _delayTimer == null) _armDelay();
      return;
    }
    _delayTimer?.cancel();
    _delayTimer = null;
    if (_showSpinner && !_holdingSpinner) {
      final shownAt = _spinShownAt;
      final elapsed = shownAt == null
          ? _minSpinnerDisplay
          : DateTime.now().difference(shownAt);
      final remaining = _minSpinnerDisplay - elapsed;
      if (remaining > Duration.zero) {
        _holdingSpinner = true;
        _holdTimer = Timer(remaining, () {
          if (!mounted) return;
          setState(() {
            _holdTimer = null;
            _holdingSpinner = false;
            _showSpinner = false;
            _spinShownAt = null;
          });
        });
      } else {
        _showSpinner = false;
        _spinShownAt = null;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final spinner = Center(
      child: CircularProgressIndicator(
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
    final child = _holdingSpinner
        ? spinner
        : widget.value.when(
            loading: () =>
                widget.loading ??
                (_showSpinner ? spinner : const SizedBox.shrink()),
            error: (err, stack) =>
                widget.error?.call(err, stack) ??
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
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                        // The raw exception helps a developer, never the diver.
                        if (kDebugMode) ...[
                          const SizedBox(height: AppSpacing.sm),
                          // Gate-finale: cap the raw dump -- at textScale 2.0
                          // the uncapped exception overflowed the bounded
                          // error column by ~280px (debug-only text).
                          Text(
                            err.toString(),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                        if (widget.onRetry != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          OutlinedButton.icon(
                            onPressed: widget.onRetry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Try again'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            data: (d) {
              if (widget.isEmpty != null && widget.isEmpty!(d)) {
                return widget.empty ??
                    const EmptyState(
                      icon: Icons.inbox_outlined,
                      title: 'Nothing here yet',
                      subtitle:
                          'When there is something to show, it will appear here.',
                    );
              }
              return widget.data(d);
            },
          );

    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;

    // Content fades in when the state changes, so a finished load never snaps.
    // The key is the phase, not the payload: a refresh that keeps showing data
    // must not re-fade. No crossfade on purpose - it would keep two scrollables
    // alive for a moment, and both would attach to the primary controller.
    return TweenAnimationBuilder<double>(
      key: ValueKey(_holdingSpinner ? 'loading' : _phase),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: AppCurves.standard,
      builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
      child: child,
    );
  }

  /// Which of the four states is on screen. Data refreshes keep the key, so
  /// only a real state change animates.
  String get _phase => widget.value.when(
        loading: () => 'loading',
        error: (_, __) => 'error',
        data: (d) =>
            widget.isEmpty != null && widget.isEmpty!(d) ? 'empty' : 'data',
      );
}
