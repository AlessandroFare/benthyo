import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/models/training.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/app_scaffold.dart';
import 'training_providers.dart';

/// The instructor's side of a training dive. Scan the diver's code, read what
/// they logged, then confirm it or send it back. The write goes through an RPC
/// that refuses to let a diver verify their own dive (see migration 098).
class VerifyDiveScreen extends ConsumerStatefulWidget {
  const VerifyDiveScreen({super.key});

  @override
  ConsumerState<VerifyDiveScreen> createState() => _VerifyDiveScreenState();
}

class _VerifyDiveScreenState extends ConsumerState<VerifyDiveScreen> {
  String? _token;
  VerificationPreview? _preview;
  bool _loading = false;
  bool _busy = false;
  String? _error;
  String? _doneMessage;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_token != null || _loading) return;
    final raw = capture.barcodes
        .map((b) => b.rawValue)
        .firstWhere((v) => v != null && v.isNotEmpty, orElse: () => null);
    if (raw == null) return;

    setState(() {
      _loading = true;
      _token = raw;
      _error = null;
    });
    try {
      final preview =
          await ref.read(trainingRepositoryProvider).previewByToken(raw);
      if (!mounted) return;
      setState(() {
        _preview = preview;
        if (preview == null) {
          _error = 'No verification found for this code.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Could not read the code: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _rescan() {
    setState(() {
      _token = null;
      _preview = null;
      _error = null;
      _doneMessage = null;
    });
  }

  Future<void> _confirm({
    required String name,
    required String number,
    required VerificationStatus action,
  }) async {
    final token = _token;
    if (token == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(trainingRepositoryProvider).confirm(
            token,
            instructorName: name,
            instructorNumber: number.isEmpty ? null : number,
            action: action,
          );
      if (!mounted) return;
      setState(() {
        _doneMessage = action == VerificationStatus.verified
            ? 'Dive verified.'
            : 'Sent back to the diver for another go.';
      });
    } catch (e) {
      if (!mounted) return;
      AppMessenger.error(context, "Verification didn't go through. Try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Verify a dive',
      body: _doneMessage != null
          ? _DoneView(message: _doneMessage!, onAgain: _rescan)
          : _preview != null
              ? _PreviewView(
                  preview: _preview!,
                  busy: _busy,
                  onConfirmed: _confirm,
                  onRescan: _rescan,
                )
              : _ScannerView(
                  loading: _loading,
                  error: _error,
                  onDetect: _onDetect,
                  onRescan: _rescan,
                ),
    );
  }
}

class _ScannerView extends StatelessWidget {
  const _ScannerView({
    required this.loading,
    required this.error,
    required this.onDetect,
    required this.onRescan,
  });

  final bool loading;
  final String? error;
  final Future<void> Function(BarcodeCapture) onDetect;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(onDetect: onDetect),
        // A framed instruction over the camera feed, so the instructor knows
        // what to point at before the first code is read.
        IgnorePointer(
          child: Container(
            color: Colors.black.withValues(alpha: 0.35),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 2),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'Point at the diver\'s verification code',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
        ),
        if (loading)
          const ColoredBox(
            color: Colors.black45,
            child: Center(child: CircularProgressIndicator()),
          ),
        if (error != null)
          Container(
            color: AppColors.ground,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline,
                    size: 40, color: AppColors.signal,),
                const SizedBox(height: AppSpacing.md),
                Text(
                  error!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: onRescan,
                  child: const Text('Scan another code'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PreviewView extends StatefulWidget {
  const _PreviewView({
    required this.preview,
    required this.busy,
    required this.onConfirmed,
    required this.onRescan,
  });

  final VerificationPreview preview;
  final bool busy;
  final Future<void> Function({
    required String name,
    required String number,
    required VerificationStatus action,
  }) onConfirmed;
  final VoidCallback onRescan;

  @override
  State<_PreviewView> createState() => _PreviewViewState();
}

class _PreviewViewState extends State<_PreviewView> {
  final _nameController = TextEditingController();
  final _numberController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    super.dispose();
  }

  bool get _alreadyResolved =>
      widget.preview.status == VerificationStatus.verified;

  @override
  Widget build(BuildContext context) {
    final p = widget.preview;
    final text = Theme.of(context).textTheme;
    final dateLabel = p.diveDate
        ?.formattedDate(Localizations.localeOf(context).languageCode);

    return ListView(
      padding: EdgeInsets.only(
        bottom: BottomPadding.of(context, minimum: AppSpacing.xl),
      ),
      children: [
        const SectionHeader(title: 'Dive'),
        _Row('Diver', p.diverName ?? 'A diver'),
        if (p.courseName != null) _Row('Course', p.courseName!),
        if (dateLabel != null) _Row('Date', dateLabel),
        if (p.maxDepthM != null) _Row('Max depth', '${p.maxDepthM} m'),
        if (p.durationMin != null) _Row('Duration', '${p.durationMin} min'),
        if (p.skills.isNotEmpty) const SectionHeader(title: 'Skills'),
        for (final s in p.skills)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 6,
            ),
            child: Row(
              children: [
                Icon(
                  s.completed
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: s.completed ? AppColors.deep : ink3On(context),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(s.name, style: text.bodyMedium)),
              ],
            ),
          ),
        const SectionHeader(title: 'Instructor'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nameController,
                enabled: !_alreadyResolved,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Your name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _numberController,
                enabled: !_alreadyResolved,
                decoration: const InputDecoration(
                  labelText: 'Instructor number (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (_alreadyResolved)
                Text(
                  'This dive has already been verified.',
                  style: text.bodySmall?.copyWith(color: ink2On(context)),
                )
              else ...[
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: widget.busy ? null : _confirm,
                    icon: const Icon(Icons.verified_outlined, size: 18),
                    label: const Text('Confirm verification'),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: widget.busy ? null : _sendBack,
                    child: const Text('Send back for resubmit'),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: widget.onRescan,
                child: const Text('Scan another code'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _confirm() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your name before confirming.')),
      );
      return;
    }
    widget.onConfirmed(
      name: name,
      number: _numberController.text.trim(),
      action: VerificationStatus.verified,
    );
  }

  void _sendBack() {
    final name = _nameController.text.trim();
    widget.onConfirmed(
      name: name.isEmpty ? 'Instructor' : name,
      number: _numberController.text.trim(),
      action: VerificationStatus.resubmit,
    );
  }
}

class _DoneView extends StatelessWidget {
  const _DoneView({required this.message, required this.onAgain});

  final String message;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified_outlined, size: 48, color: AppColors.deep),
          const SizedBox(height: AppSpacing.md),
          Text(message, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: onAgain,
            child: const Text('Verify another dive'),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 4,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.rule)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: ink3On(context),
                    letterSpacing: 1.2,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
