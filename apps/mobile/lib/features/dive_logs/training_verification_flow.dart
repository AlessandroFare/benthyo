import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';
import 'dive_log_detail_screen.dart' show showVerificationQrSheet;
import 'training_providers.dart';

/// The first thing a diver sees when they log a training dive.
///
/// A training log is the only kind of dive in the app that someone else has to
/// sign off, so the form explains the three states before it asks for anything:
/// nothing is worse than filling twenty fields and then learning the dive is
/// waiting on an instructor.
class TrainingIntroStep extends StatelessWidget {
  const TrainingIntroStep({super.key, required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('How to log a training dive', style: text.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Fill in the dive, then send it to your instructor. They check it '
            'against the skills you practised that day.',
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('How verification works', style: text.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'After you send it, the log shows one of three states.',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.md),
          const _StateRow(
            label: 'PENDING',
            colour: AppColors.signal,
            body: 'Sent, and waiting for your instructor to look at it.',
          ),
          const _StateRow(
            label: 'VERIFIED',
            colour: AppColors.deep,
            body: 'Checked and signed off. The dive counts toward your next '
                'certification.',
          ),
          const _StateRow(
            label: 'RESUBMIT',
            colour: AppColors.warning,
            body: 'Your instructor asked for a change, usually a missing '
                'skill. Fix it and send it again.',
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: onNext,
              child: const Text('Next'),
            ),
          ),
        ],
      ),
    );
  }
}

class _StateRow extends StatelessWidget {
  const _StateRow({
    required this.label,
    required this.colour,
    required this.body,
  });

  final String label;
  final Color colour;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: colour.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              label,
              style: text.labelSmall?.copyWith(
                color: colour,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              body,
              style: text.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The last page of a training log: choose how to send it for verification.
///
/// Two ways, because in the field only one of them is ever possible. With the
/// instructor standing there, scanning their diver card addresses the dive to
/// them by name. Without them, the log is simply put in the queue and the diver
/// shows the code it returns.
class SubmitForVerificationScreen extends ConsumerStatefulWidget {
  const SubmitForVerificationScreen({super.key, required this.logId});

  final String logId;

  @override
  ConsumerState<SubmitForVerificationScreen> createState() =>
      _SubmitForVerificationScreenState();
}

class _SubmitForVerificationScreenState
    extends ConsumerState<SubmitForVerificationScreen> {
  bool _busy = false;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _plainSubmit() async {
    setState(() => _busy = true);
    try {
      final verification = await ref
          .read(trainingRepositoryProvider)
          .requestVerification(widget.logId);
      ref.invalidate(diveLogVerificationProvider(widget.logId));
      if (!mounted) return;
      await showVerificationQrSheet(context, verification);
      if (!mounted) return;
      context.go('/dive-logs/${widget.logId}');
    } catch (e) {
      _snack('Could not send the log: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scanInstructor() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _InstructorQrScanner()),
    );
    if (raw == null || !mounted) return;
    final username = instructorUsernameFrom(raw);
    if (username == null) {
      _snack('That code is not an instructor card.');
      return;
    }

    setState(() => _busy = true);
    try {
      final repository = ref.read(trainingRepositoryProvider);
      final pending = await repository.requestVerification(widget.logId);
      final name = await repository.assignInstructor(pending.token, username);
      final updated = await repository.requestVerification(widget.logId);
      ref.invalidate(diveLogVerificationProvider(widget.logId));
      if (!mounted) return;
      _snack('Sent to $name. Show them this code to confirm it.');
      await showVerificationQrSheet(context, updated);
      if (!mounted) return;
      context.go('/dive-logs/${widget.logId}');
    } catch (e) {
      _snack('Could not send the log: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          MediaQuery.paddingOf(context).top + 16,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              kicker: 'Training',
              title: 'Submit for verification',
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go('/dive-logs'),
            ).enter(context),            const SizedBox(height: 22),
            const Text(
              'You are sending this dive to your instructor for verification.',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Choose how to send it.',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13.5,
                color: ink2On(context),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Center(
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: AppColors.water,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.qr_code_2,
                  size: 52,
                  color: AppColors.deep,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Scan your instructor’s diver card',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 12.5,
                color: ink2On(context),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppCta(
              label: 'Verify by QR code',
              enabled: !_busy,
              onTap: _scanInstructor,
            ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                  child: Text(
                    'No code?',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12.5,
                      color: ink2On(context),
                    ),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            AppGhostButton(
              label: 'Submit log for verification',
              onTap: _busy ? null : _plainSubmit,
            ),
            const SizedBox(height: AppSpacing.xl),
            TextButton.icon(
              onPressed: () => context.go('/dive-logs/${widget.logId}/edit'),
              icon: const Icon(Icons.chevron_left),
              label: const Text('Back to edit log'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reads the diver card's link into a username. The card encodes
/// `.../#​/u/<handle>`, so the handle sits in the fragment, not the path; a bare
/// handle is accepted too, since an instructor may print it on their own card.
String? instructorUsernameFrom(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return null;
  final handlePattern = RegExp(r'^[a-z0-9_]{3,30}$');
  final uri = Uri.tryParse(value);
  if (uri != null) {
    final fragment = uri.fragment.replaceFirst(RegExp(r'^/'), '');
    final segments = <String>[
      ...uri.pathSegments.where((s) => s.isNotEmpty),
      if (fragment.isNotEmpty)
        ...fragment.split('/').where((s) => s.isNotEmpty),
    ];
    final u = segments.indexOf('u');
    if (u >= 0 && u + 1 < segments.length) {
      final handle = segments[u + 1].toLowerCase();
      if (handlePattern.hasMatch(handle)) return handle;
    }
  }
  final handle = value.toLowerCase();
  return handlePattern.hasMatch(handle) ? handle : null;
}

/// Full-screen camera for the instructor's card. Pops with the raw payload.
class _InstructorQrScanner extends StatefulWidget {
  const _InstructorQrScanner();

  @override
  State<_InstructorQrScanner> createState() => _InstructorQrScannerState();
}

class _InstructorQrScannerState extends State<_InstructorQrScanner> {
  bool _done = false;

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    final raw = capture.barcodes
        .map((b) => b.rawValue)
        .firstWhere((v) => v != null && v.isNotEmpty, orElse: () => null);
    if (raw == null) return;
    _done = true;
    Navigator.of(context).pop(raw);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan the instructor card')),
      body: Stack(
        children: [
          MobileScanner(onDetect: _onDetect),
          const Positioned(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom: AppSpacing.xl,
            child: Text(
              'Point the camera at the QR code on your instructor’s diver card.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}