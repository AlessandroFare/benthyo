import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';

/// Matches the handles the database notifies (migration 080).
final _mention = RegExp(r'@([A-Za-z0-9_]{3,30})');

/// A post or comment body where every `@username` is tappable and opens that
/// diver's profile. Where there is no mention it renders as plain text.
class MentionText extends StatefulWidget {
  const MentionText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  State<MentionText> createState() => _MentionTextState();
}

class _MentionTextState extends State<MentionText> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild the recognizers for this frame; the text is short so the cost is
    // a handful of objects.
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final base = widget.style ??
        Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45);
    final link = base?.copyWith(
      color: AppColors.deep,
      fontWeight: FontWeight.w600,
    );

    final spans = <InlineSpan>[];
    var index = 0;
    for (final match in _mention.allMatches(widget.text)) {
      if (match.start > index) {
        spans.add(TextSpan(text: widget.text.substring(index, match.start)));
      }
      final handle = match.group(1)!;
      final recognizer = TapGestureRecognizer()
        ..onTap = () => context.push('/u/$handle');
      _recognizers.add(recognizer);
      spans.add(TextSpan(text: match.group(0), style: link, recognizer: recognizer));
      index = match.end;
    }
    if (index < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(index)));
    }

    return Text.rich(TextSpan(style: base, children: spans));
  }
}
