import 'package:flutter/widgets.dart';

/// Height to keep clear at the bottom of a scrollable: the floating tab
/// bar's footprint when the Scaffold extends its body under it (there
/// `padding.bottom` carries the bar), else the system inset, never less
/// than [minimum]. Use instead of a SafeArea, which would shrink the
/// viewport and cut rows at the bar.
class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key});

  static double of(BuildContext context, {double minimum = 16}) {
    final viewPadding = MediaQuery.viewPaddingOf(context).bottom;
    final padding = MediaQuery.paddingOf(context).bottom;
    final clear = viewPadding > padding ? viewPadding : padding;
    return clear > minimum ? clear : minimum;
  }

  @override
  Widget build(BuildContext context) => SizedBox(height: of(context));
}
