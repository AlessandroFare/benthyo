import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/enums.dart';
import '../../core/offline/guest_dive_drafts.dart';
import '../../core/settings/units.dart';
import '../../core/sound/app_sound.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/sounding.dart';
import '../dive_sites/dive_sites_providers.dart';
import '../dive_sites/widgets/site_picker_sheet.dart';
import 'dive_logs_providers.dart';

/// Minimal dive log flow — depth, duration, optional site (Apple Watch style).
class QuickLogScreen extends ConsumerStatefulWidget {
  const QuickLogScreen({super.key, this.initialSiteId});

  final String? initialSiteId;

  @override
  ConsumerState<QuickLogScreen> createState() => _QuickLogScreenState();
}

class _QuickLogScreenState extends ConsumerState<QuickLogScreen> {
  double _depthM = 18;
  int _durationMin = 45;
  DiveType _diveType = DiveType.scuba;
  bool _loading = false;
  DateTime _diveDate = dateOnly(DateTime.now());

  /// Optional site; pre-filled when quick-log is opened from a site page.
  String? _siteId;
  String? _siteName;

  @override
  void initState() {
    super.initState();
    _siteId = widget.initialSiteId;
  }

  /// Each type gets its own plausible starting depth, so switching to snorkel
  /// never carries an 18 m default into a 5 m session.
  void _setDiveType(DiveType type) {
    if (type == _diveType) return;
    setState(() {
      _diveType = type;
      _depthM = switch (type) {
        DiveType.scuba => 18,
        DiveType.snorkel => 5,
        DiveType.freedive => 15,
      };
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _diveDate,
      firstDate: DateTime(1980),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _diveDate = dateOnly(picked));
  }

  /// The sounding: the save confirmation is the depth itself.
  Future<void> _playSounding() => showSounding(
        context,
        depthM: _depthM.round(),
        units: ref.read(unitsProvider),
      );

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      final user = ref.read(supabaseClientProvider).auth.currentUser;
      if (user == null) {
        await _saveGuestDraft();
        return;
      }

      await ref.read(diveLogsRepositoryProvider).create(
            userId: user.id,
            input: DiveLogCreateInput(
              diveDate: _diveDate,
              diveSiteId: _siteId,
              diveType: _diveType,
              maxDepthM: _depthM,
              durationMin: _durationMin,
            ),
            isOnline: await ref.read(isOnlineProvider.future),
          );
      ref.invalidate(diveLogsProvider);

      if (mounted) {
        AppSound.play(SoundMoment.success);
        await _playSounding();
        if (!mounted) return;
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        AppMessenger.error(
          context,
          "Couldn't save the dive. Check your connection and try again.",
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// A signed-out diver still keeps the dive: it waits on this device and the
  /// first account that signs in claims it.
  Future<void> _saveGuestDraft() async {
    final id = const Uuid().v4();
    await GuestDiveDrafts.add(
      DiveLogCreateInput(
        diveDate: _diveDate,
        diveSiteId: _siteId,
        diveType: _diveType,
        maxDepthM: _depthM,
        durationMin: _durationMin,
      ).toPayload('', id, synced: false)
        ..remove('user_id'),
    );
    if (!mounted) return;
    AppSound.play(SoundMoment.success);
    AppMessenger.success(
      context,
      'Saved on this device — sign in to sync the dive.',
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final units = ref.watch(unitsProvider);
    final siteLabel = _siteId == null
        ? 'Optional'
        : (_siteName ??
            ref.watch(diveSiteProvider(_siteId!)).valueOrNull?.name ??
            'Loading…');
    final (depthMin, depthMax, depthDivisions) = switch (_diveType) {
      DiveType.scuba => units.isMetric ? (5.0, 60.0, 11) : (20.0, 200.0, 18),
      DiveType.snorkel => units.isMetric ? (0.0, 15.0, 15) : (0.0, 50.0, 10),
      DiveType.freedive => units.isMetric ? (0.0, 40.0, 8) : (0.0, 130.0, 13),
    };

    return AppScaffold(
      title: 'Quick log',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg).copyWith(
        bottom: BottomPadding.of(context, minimum: AppSpacing.lg),
      ),
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Text(
                  'Log a dive in seconds',
                  style: textTheme.headlineLarge,
                ),
                const SizedBox(height: AppSpacing.lg),
                InkWell(
                  onTap: _pickDate,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm + 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DIVE DATE',
                                style: textTheme.labelSmall?.copyWith(
                                  color: ink3On(context),
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _diveDate.formattedDate(
                                    Localizations.localeOf(context).languageCode,
                                  ),
                                style: textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: ink3On(context),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.rule),
                InkWell(
                  onTap: () async {
                    final site = await SitePickerSheet.pick(context);
                    if (site != null && mounted) {
                      setState(() {
                        _siteId = site.id;
                        _siteName = site.name;
                      });
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm + 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DIVE SITE',
                                style: textTheme.labelSmall?.copyWith(
                                  color: ink3On(context),
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                siteLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.place_outlined,
                          size: 18,
                          color: ink3On(context),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.rule),
                const SizedBox(height: AppSpacing.lg),
                _DiveTypeRow(value: _diveType, onChanged: _setDiveType),
                const SizedBox(height: AppSpacing.lg),
                _Metric(
                  label: 'MAX DEPTH',
                  value: units.depth(_depthM),
                  child: Slider(
                    value: units.isMetric ? _depthM : _depthM * 3.28084,
                    min: depthMin,
                    max: depthMax,
                    divisions: depthDivisions,
                    label: units.depth(_depthM),
                    onChanged: (v) => setState(
                      () => _depthM = units.depthFromDisplay(v),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _Metric(
                  label: 'DURATION',
                  value: '$_durationMin min',
                  child: Slider(
                    value: _durationMin.toDouble(),
                    min: 10,
                    max: 120,
                    divisions: 22,
                    label: '$_durationMin min',
                    onChanged: (v) => setState(() => _durationMin = v.round()),
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: AppColors.ground,
              border: Border(top: BorderSide(color: AppColors.rule)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save dive'),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DiveTypeRow extends StatelessWidget {
  const _DiveTypeRow({required this.value, required this.onChanged});

  final DiveType value;
  final ValueChanged<DiveType> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'DIVE TYPE',
          style: textTheme.labelSmall?.copyWith(
            color: ink3On(context),
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: AppSpacing.xs + 2),
        Row(
          children: [
            for (final type in DiveType.values) ...[
              if (type != DiveType.values.first)
                const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _TypeSegment(
                  label: type.label,
                  selected: type == value,
                  onTap: () => onChanged(type),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _TypeSegment extends StatelessWidget {
  const _TypeSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.ink : ink2On(context);

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(
              color: selected ? AppColors.ink : AppColors.rule,
              width: selected ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Text(
            label.toUpperCase(),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                  letterSpacing: 1,
                ),
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.child,
  });

  final String label;
  final String value;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                label,
                style: textTheme.labelSmall?.copyWith(
                  color: ink3On(context),
                  letterSpacing: 0.8,
                ),
              ),
            ),
            Text(value, style: textTheme.displayMedium),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        child,
      ],
    );
  }
}
