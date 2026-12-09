import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:benthyo/core/theme/app_theme.dart';

/// The bug this guards: a card painted with a fixed light surface kept the
/// dark theme's light text, so list rows and profile cards disappeared. Every
/// theme must keep ink readable on the surfaces the widgets resolve from it.
double _luminance(Color c) {
  // WCAG relative luminance: linearised channels, 0.2126/0.7152/0.0722.
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  final r = channel(c.r);
  final g = channel(c.g);
  final b = channel(c.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

ThemeData _theme(String name) => switch (name) {
      'light' => AppTheme.light(),
      'dark' => AppTheme.dark(),
      _ => AppTheme.sunlight(),
    };

void main() {
  // testWidgets, like widget_test.dart: AppTheme builds text styles through
  // google_fonts, which needs a test zone and a binding.
  for (final name in ['light', 'dark', 'sunlight']) {
    testWidgets('$name: body ink reads on the page and on cards', (tester) async {
      final scheme = _theme(name).colorScheme;
      expect(contrast(scheme.onSurface, scheme.surface), greaterThan(4.5));
      expect(
        contrast(scheme.onSurface, scheme.surfaceContainerHighest),
        greaterThan(4.5),
      );
    });

    testWidgets('$name: chips and insets keep the ink readable', (tester) async {
      final scheme = _theme(name).colorScheme;
      expect(
        contrast(scheme.onSurface, scheme.primaryContainer),
        greaterThan(4.5),
      );
      expect(
        contrast(scheme.onSurfaceVariant, scheme.surfaceContainerHighest),
        greaterThan(4.5),
      );
    });

    testWidgets('$name: the card border is distinguishable from its fill', (tester) async {
      final scheme = _theme(name).colorScheme;
      expect(
        contrast(scheme.outline, scheme.surfaceContainerHighest),
        greaterThan(1.15),
      );
    });
  }
}