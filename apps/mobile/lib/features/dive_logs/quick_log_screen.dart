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
import '../../core/widgets/sounding.dart';
import '../../core/widgets/ui_kit.dart';
import '../../core/widgets/wheel_picker_sheet.dart';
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

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.paddingOf(context).top + 10,
                16,
                BottomPadding.of(context, minimum: AppSpacing.lg),
              ),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Row(
                  children: [
                    AppIconButton(
                      icon: Icons.arrow_back,
                      tooltip: 'Back',
                      onTap: () => context.canPop()
                          ? context.pop()
                          : context.go('/dive-logs'),
                    ),
                    const SizedBox(width: 12),
                    Kicker('Quick log', color: kickerOn(context)),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Log a dive in seconds',
                  style: TextStyle(
                    fontFamily: 'Barlow Condensed',
                    fontSize: 38,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    color: inkOn(context),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Forty seconds, offline on the boat — it syncs when you '
                  'surface.',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    height: 1.4,
                    color: ink2On(context),
                  ),
                ),
                const SizedBox(height: 18),
                AppField(
                  label: 'Dive date',
                  value: _diveDate.formattedDate(
                    Localizations.localeOf(context).languageCode,
                  ),
                  icon: Icons.calendar_today_outlined,
                  onTap: _pickDate,
                  chevron: false,
                ),
                const SizedBox(height: 10),
                AppField(
                  label: 'Dive site',
                  value: siteLabel,
                  icon: Icons.place_outlined,
                  onTap: () async {
                    final site = await SitePickerSheet.pick(context);
                    if (site != null && mounted) {
                      setState(() {
                        _siteId = site.id;
                        _siteName = site.name;
                      });
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                _DiveTypeRow(value: _diveType, onChanged: _setDiveType),
                const SizedBox(height: AppSpacing.lg),
                _Metric(
                  label: 'MAX DEPTH',
                  value: units.depth(_depthM),
                  onTapValue: () async {
                    final values = [
                      for (var v = depthMin.ceil(); v <= depthMax; v++)
                        if (v > 0) v,
                    ];
                    final display =
                        units.isMetric ? _depthM : _depthM * 3.28084;
                    final picked = await showWheelPickerSheet<int>(
                      context: context,
                      title: 'Max depth',
                      values: values,
                      initialValue: display.round().clamp(
                            values.first,
                            values.last,
                          ),
                      labelBuilder: (v) => units.isMetric ? '$v m' : '$v ft',
                    );
                    if (picked != null && mounted) {
                      setState(
                        () =>
                            _depthM = units.depthFromDisplay(picked.toDouble()),
                      );
                    }
                  },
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
                  onTapValue: () async {
                    final picked = await showWheelPickerSheet<int>(
                      context: context,
                      title: 'Duration',
                      values: [for (var v = 1; v <= 180; v++) v],
                      initialValue: _durationMin,
                      labelBuilder: (v) => '$v min',
                    );
                    if (picked != null && mounted) {
                      setState(() => _durationMin = picked);
                    }
                  },
                  child: Slider(
                    value: _durationMin.toDouble().clamp(5, 180),
                    min: 5,
                    max: 180,
                    divisions: 35,
                    label: '$_durationMin min',
                    onChanged: (v) => setState(() => _durationMin = v.round()),
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  groundOn(context).withValues(alpha: 0),
                  groundOn(context),
                  groundOn(context),
                ],
                stops: const [0, 0.35, 1],
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: AppCta(
                  label: 'Save dive',
                  icon: Icons.check,
                  enabled: !_loading,
                  onTap: _submit,
                  child: _loading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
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
    return AppSegmented(
      items: [for (final type in DiveType.values) type.label],
      index: DiveType.values.indexOf(value),
      expand: true,
      onChanged: (i) => onChanged(DiveType.values[i]),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.child,
    this.onTapValue,
  });

  final String label;
  final String value;
  final Widget child;

  /// When set, the big value opens an exact-value picker.
  final VoidCallback? onTapValue;

  @override
  Widget build(BuildContext context) {
    final number = Text(
      value,
      style: TextStyle(
        fontFamily: 'Barlow Condensed',
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1,
        color: kickerOn(context),
      ),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Kicker(label, color: ink2On(context))),
              if (onTapValue == null)
                number
              else
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTapValue,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      number,
                      const SizedBox(width: 4),
                      Icon(Icons.tune, size: 15, color: ink3On(context)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          child,
        ],
      ),
    );
  }
}
