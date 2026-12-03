import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

Future<T?> showWheelPickerSheet<T>({
  required BuildContext context,
  required String title,
  required List<T> values,
  required T initialValue,
  required String Function(T value) labelBuilder,
  String? unit,
}) {
  var selectedIndex = values.indexOf(initialValue);
  if (selectedIndex < 0) selectedIndex = 0;
  final scheme = Theme.of(context).colorScheme;
  final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: scheme.surfaceContainerHighest,
    isScrollControlled: true,
    showDragHandle: true,
    sheetAnimationStyle:
        reduceMotion ? AnimationStyle.noAnimation : null,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.lg),
      ),
    ),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          final textTheme = Theme.of(context).textTheme;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(
                          Icons.close,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          style: textTheme.headlineSmall,
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            Navigator.pop(context, values[selectedIndex]),
                        style: TextButton.styleFrom(
                          foregroundColor: scheme.onSurface,
                        ),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                  if (unit != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(
                        unit,
                        textAlign: TextAlign.center,
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  SizedBox(
                    height: 220,
                    child: ListWheelScrollView.useDelegate(
                      itemExtent: 64,
                      perspective: 0.003,
                      diameterRatio: 1.4,
                      // A tick per detent: the wheel is read with one thumb on
                      // a boat, where the text under it is not always visible.
                      onSelectedItemChanged: (index) {
                        HapticFeedback.selectionClick();
                        setState(() => selectedIndex = index);
                      },
                      controller: FixedExtentScrollController(
                        initialItem: selectedIndex,
                      ),
                      childDelegate: ListWheelChildBuilderDelegate(
                        childCount: values.length,
                        builder: (context, index) {
                          final selected = index == selectedIndex;
                          return Center(
                            child: Text(
                              labelBuilder(values[index]),
                              style: selected
                                  ? textTheme.displaySmall
                                  : textTheme.headlineSmall?.copyWith(
                                      color: scheme.onSurfaceVariant
                                          .withValues(alpha: 0.45),
                                    ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Future<T?> showOptionSheet<T>({
  required BuildContext context,
  required String title,
  required List<T> options,
  required String Function(T option) labelBuilder,
  T? selected,
}) {
  final scheme = Theme.of(context).colorScheme;
  final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: scheme.surfaceContainerHighest,
    isScrollControlled: true,
    showDragHandle: true,
    sheetAnimationStyle:
        reduceMotion ? AnimationStyle.noAnimation : null,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.lg),
      ),
    ),
    builder: (context) {
      final textTheme = Theme.of(context).textTheme;
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Text(title, style: textTheme.headlineSmall),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: ListView(
                shrinkWrap: true,
                children: options.map((option) {
                  final isSelected = selected == option;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.pop(context, option),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm + 2,
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: scheme.outline),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                labelBuilder(option),
                                style: textTheme.bodyMedium,
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                Icons.check,
                                size: 18,
                                color: scheme.onSurface,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      );
    },
  );
}
