import 'package:flutter/widgets.dart';

/// Height of the bottom system bar, never less than [minimum]. Use it as the
/// bottom padding of a page scrollable instead of wrapping the page in a
/// SafeArea, which would shrink the viewport and cut rows at the bar.
class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key});

  static double of(BuildContext context, {double minimum = 16}) {
    final viewPadding = MediaQuery.viewPaddingOf(context).bottom;
    return viewPadding > minimum ? viewPadding : minimum;
  }

  @override
  Widget build(BuildContext context) => SizedBox(height: of(context));
}