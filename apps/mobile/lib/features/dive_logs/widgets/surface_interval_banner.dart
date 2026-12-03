import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../dive_logs_providers.dart';
import '../surface_interval.dart';

class SurfaceIntervalBanner extends ConsumerStatefulWidget {
  const SurfaceIntervalBanner({super.key});

  @override
  ConsumerState<SurfaceIntervalBanner> createState() =>
      _SurfaceIntervalBannerState();
}

class _SurfaceIntervalBannerState extends ConsumerState<SurfaceIntervalBanner> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(diveLogsProvider);
    return logsAsync.when(
      data: (logs) {
        final status = SurfaceIntervalStatus.fromLogs(logs);
        if (status == null) return const SizedBox.shrink();
        if (status.canFlyNow && status.canDiveNow) {
          return const SizedBox.shrink();
        }

        final scheme = Theme.of(context).colorScheme;
        final labelStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 1.2,
            );

        return Container(
          margin: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            0,
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: scheme.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('SURFACE INTERVAL', style: labelStyle),
              const SizedBox(height: 6),
              if (!status.canDiveNow)
                Text(
                  'Next dive OK in ${formatDuration(status.untilNextDive)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              if (!status.canFlyNow)
                Text(
                  'No-fly until ${status.noFlyAt.hour.toString().padLeft(2, '0')}:${status.noFlyAt.minute.toString().padLeft(2, '0')} '
                  '(${formatDuration(status.untilNoFly)} left)',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              if (status.multiDiveDay)
                Text(
                  'Multiple dives today — using conservative timers.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}
