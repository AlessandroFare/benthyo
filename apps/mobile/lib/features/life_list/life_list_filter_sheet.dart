import 'package:material_ui/material_ui.dart';

import '../../core/models/enums.dart';
import '../../core/theme/app_theme.dart';

class LifeListFilterSheet extends StatefulWidget {
  const LifeListFilterSheet({
    super.key,
    required this.selectedTypes,
  });

  final Set<SiteType> selectedTypes;

  @override
  State<LifeListFilterSheet> createState() => _LifeListFilterSheetState();
}

class _LifeListFilterSheetState extends State<LifeListFilterSheet> {
  late Set<SiteType> _selected;

  static const _categories = [
    (SiteType.reef, 'Reef', Icons.water_outlined),
    (SiteType.wreck, 'Wreck', Icons.directions_boat_outlined),
    (SiteType.wall, 'Wall', Icons.landscape_outlined),
    (SiteType.pinnacle, 'Pelagic', Icons.waves_outlined),
    (SiteType.muck, 'Macro', Icons.visibility_outlined),
    (SiteType.cave, 'Cave', Icons.terrain_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _selected = Set.from(widget.selectedTypes);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FILTERS',
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 1.2,
                        ),
                      ),
                      Text('Life list', style: textTheme.headlineSmall),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close filters',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 2,
              mainAxisSpacing: AppSpacing.sm,
              crossAxisSpacing: AppSpacing.sm,
              childAspectRatio: 2.6,
              children: _categories.map((item) {
                final selected = _selected.contains(item.$1);
                return InkWell(
                  onTap: () {
                    setState(() {
                      if (selected) {
                        _selected.remove(item.$1);
                      } else {
                        _selected.add(item.$1);
                      }
                    });
                  },
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm + 2,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? scheme.onSurface : null,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(
                        color: selected ? scheme.onSurface : scheme.outline,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          item.$3,
                          size: 18,
                          color: selected
                              ? scheme.surface
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            item.$2,
                            style: textTheme.labelMedium?.copyWith(
                              color: selected
                                  ? scheme.surface
                                  : scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (selected)
                          Icon(
                            Icons.check,
                            color: scheme.surface,
                            size: 16,
                          ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.md),
            TextButton.icon(
              onPressed: () => setState(_selected.clear),
              icon: const Icon(Icons.clear, size: 18),
              label: const Text('Clear all'),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              onPressed: () => Navigator.pop(context, _selected),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<Set<SiteType>?> showLifeListFilterSheet({
  required BuildContext context,
  required Set<SiteType> selectedTypes,
}) {
  final scheme = Theme.of(context).colorScheme;
  return showModalBottomSheet<Set<SiteType>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: scheme.surfaceContainerHighest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.lg),
      ),
    ),
    builder: (context) => LifeListFilterSheet(selectedTypes: selectedTypes),
  );
}
