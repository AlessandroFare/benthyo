import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/api_config.dart';

/// Opens a hosted legal page (the dashboard serves /privacy and /terms).
Future<void> openLegalPage(BuildContext context, String path) async {
  final uri = Uri.parse('${ApiConfig.webBaseUrl}$path');
  final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not open $uri')),
    );
  }
}

/// Sign-up agreement: terms, privacy policy, and the zero-tolerance rule for
/// abusive content that App Store guideline 1.2 requires.
class LegalNotice extends StatefulWidget {
  const LegalNotice({super.key});

  @override
  State<LegalNotice> createState() => _LegalNoticeState();
}

class _LegalNoticeState extends State<LegalNotice> {
  late final TapGestureRecognizer _terms = TapGestureRecognizer()
    ..onTap = () => openLegalPage(context, '/terms');
  late final TapGestureRecognizer _privacy = TapGestureRecognizer()
    ..onTap = () => openLegalPage(context, '/privacy');

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final linkStyle = TextStyle(
      color: scheme.primary,
      decoration: TextDecoration.underline,
    );
    final base = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
          height: 1.5,
        );
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          const TextSpan(text: 'By creating an account you agree to the '),
          TextSpan(text: 'Terms', style: linkStyle, recognizer: _terms),
          const TextSpan(text: ' and the '),
          TextSpan(text: 'Privacy Policy', style: linkStyle, recognizer: _privacy),
          const TextSpan(
            text: '. There is zero tolerance for abusive or objectionable '
                'content: report it or block the person from any profile, '
                'message or post.',
          ),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}

/// Compact version for the sign-in screen footer.
class LegalFooter extends StatefulWidget {
  const LegalFooter({super.key});

  @override
  State<LegalFooter> createState() => _LegalFooterState();
}

class _LegalFooterState extends State<LegalFooter> {
  late final TapGestureRecognizer _terms = TapGestureRecognizer()
    ..onTap = () => openLegalPage(context, '/terms');
  late final TapGestureRecognizer _privacy = TapGestureRecognizer()
    ..onTap = () => openLegalPage(context, '/privacy');

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final linkStyle = TextStyle(
      color: scheme.primary,
      decoration: TextDecoration.underline,
    );
    return Text.rich(
      TextSpan(
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
        children: [
          TextSpan(text: 'Terms', style: linkStyle, recognizer: _terms),
          const TextSpan(text: ' · '),
          TextSpan(text: 'Privacy Policy', style: linkStyle, recognizer: _privacy),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}
