import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/icons/benthyo_icons.dart';
import '../../core/models/dive_log.dart';
import '../../core/models/enums.dart';
import '../../core/models/training.dart';
import '../../core/offline/guest_dive_drafts.dart';
import '../../core/settings/units.dart';
import '../../core/sound/app_sound.dart';
import '../../core/sound/tap_sound_region.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/choice_cards.dart';
import '../../core/widgets/sounding.dart';
import '../../core/widgets/spring_sheet.dart';
import '../../core/widgets/sound_toggles.dart';
import '../../core/widgets/ui_kit.dart';
import '../../core/widgets/wheel_picker_sheet.dart';
import '../auth/auth_providers.dart';
import '../dive_sites/dive_sites_providers.dart';
import '../dive_sites/widgets/site_picker_sheet.dart';
import '../gear/gear_providers.dart';
import '../operators/widgets/operator_picker_sheet.dart';
import '../social/buddies_providers.dart';
import 'dive_logs_providers.dart';
import 'paper_logbook_providers.dart';
import 'training_providers.dart';
import 'training_verification_flow.dart';

class DiveLogCreateScreen extends ConsumerStatefulWidget {
  const DiveLogCreateScreen({super.key, this.initialSiteId, this.initialLog});

  final String? initialSiteId;

  /// When set the screen edits this log instead of creating a new one.
  final DiveLog? initialLog;

  bool get isEditing => initialLog != null;

  @override
  ConsumerState<DiveLogCreateScreen> createState() =>
      _DiveLogCreateScreenState();
}

class _DiveLogCreateScreenState extends ConsumerState<DiveLogCreateScreen> {
  late DateTime _diveDate = dateOnly(DateTime.now());
  String? _siteId;
  String? _siteName;
  GasMix _gasMix = GasMix.air;
  DiveType _diveType = DiveType.scuba;
  CurrentStrength? _current;
  SurgeStrength? _surge;
  WaterEntry? _waterEntry;
  WaterType? _waterType;
  BodyOfWater? _bodyOfWater;
  WeightFeel? _weightFeel;
  CylinderMaterial? _cylinderMaterial;
  double? _o2Pct;
  double? _n2Pct;
  double? _hePct;
  String? _operatorId;
  String? _operatorName;
  LogKind _logKind = LogKind.recreational;
  String? _courseId;
  String? _courseName;
  final List<DiveLogSkillInput> _skills = [];
  double _maxDepthM = 18;
  int _durationMin = 45;
  double _visibilityM = 15;
  int _feelLevel = 3;
  int? _diveNumber;
  double? _avgDepthM;
  TimeOfDay? _entryTime;
  TimeOfDay? _exitTime;
  double? _entryLat;
  double? _entryLng;
  double? _exitLat;
  double? _exitLng;
  double? _tankStartBar;
  double? _tankEndBar;
  double? _tankSizeL;
  double? _waterTempSurfaceC;
  double? _waterTempBottomC;
  SkyCondition? _sky;
  double? _airTempC;
  WindStrength? _wind;
  double? _swellM;
  SuitType? _suit;
  double? _weightKg;
  final Set<String> _gearItemIds = {};
  final _buddyController = TextEditingController();
  final _notesController = TextEditingController();
  int? _rating;
  bool _loading = false;
  Map<String, String> _errors = {};

  /// The form runs as steps, the way PADI's paper logbook is filled in: the
  /// kind of dive decides what the later steps ask, so it comes first.
  int _step = 0;
  static const _lastStep = 5;

  /// A training log explains how verification works before it asks for
  /// anything, once. Editing an existing log goes straight to the fields: the
  /// states have long since been read.
  bool _trainingIntroSeen = false;
  static const _stepTitles = [
    'Kind of dive',
    'Basics',
    'The dive',
    'Conditions',
    'More detail',
    'Your take',
  ];

  static const _metricDepthValues = [
    6,
    10,
    12,
    15,
    18,
    21,
    24,
    27,
    30,
    35,
    40,
    45,
    50,
    60,
  ];
  static const _imperialDepthValues = [
    20,
    30,
    40,
    50,
    60,
    70,
    80,
    90,
    100,
    110,
    120,
    130,
    150,
    180,
    200,
  ];
  static const _metricVisibilityValues = [3, 5, 8, 10, 12, 15, 20, 25, 30, 40];
  static const _imperialVisibilityValues = [
    10,
    15,
    25,
    30,
    40,
    50,
    60,
    80,
    100,
    130,
  ];
  static const _durationValues = [
    20,
    30,
    35,
    40,
    45,
    50,
    55,
    60,
    70,
    80,
    90,
    100,
    110,
    120,
  ];
  static const _feelLabels = [
    'Very easy',
    'Easy',
    'Comfortable',
    'Moderate',
    'Challenging',
    'Hard',
  ];

  // Line icons for the card grids: one per answer, drawn for the answer, so
  // the grid can be read without reading every label. PADI's logbook does the
  // same — a turtle for visibility, a wave profile for swell — and it is why
  // the old Material stand-ins (`waves` six times, `checkroom` six times) read
  // as one answer given six times.
  static const _diveTypeIcons = <DiveType, BenthyoGlyph>{
    DiveType.scuba: BenthyoGlyph.diveScuba,
    DiveType.snorkel: BenthyoGlyph.diveSnorkel,
    DiveType.freedive: BenthyoGlyph.diveFreedive,
  };
  static const _entryIcons = <WaterEntry, BenthyoGlyph>{
    WaterEntry.shore: BenthyoGlyph.entryShore,
    WaterEntry.boat: BenthyoGlyph.entryBoat,
    WaterEntry.liveaboard: BenthyoGlyph.entryLiveaboard,
    WaterEntry.other: BenthyoGlyph.more,
  };
  static const _waterTypeIcons = <WaterType, BenthyoGlyph>{
    WaterType.salt: BenthyoGlyph.saltWater,
    WaterType.fresh: BenthyoGlyph.freshWater,
  };
  static const _bodyIcons = <BodyOfWater, BenthyoGlyph>{
    BodyOfWater.ocean: BenthyoGlyph.ocean,
    BodyOfWater.sea: BenthyoGlyph.sea,
    BodyOfWater.lake: BenthyoGlyph.lake,
    BodyOfWater.quarry: BenthyoGlyph.quarry,
    BodyOfWater.river: BenthyoGlyph.river,
    BodyOfWater.spring: BenthyoGlyph.spring,
    BodyOfWater.other: BenthyoGlyph.more,
  };
  static const _gasIcons = <GasMix, BenthyoGlyph>{
    GasMix.air: BenthyoGlyph.gasAir,
    GasMix.nitrox32: BenthyoGlyph.gasNitrox,
    GasMix.nitrox36: BenthyoGlyph.gasNitrox,
    GasMix.nitrox40: BenthyoGlyph.gasNitrox,
    GasMix.enriched: BenthyoGlyph.gasNitrox,
    GasMix.trimix: BenthyoGlyph.gasTrimix,
    GasMix.rebreather: BenthyoGlyph.gasRebreather,
  };
  static const _cylinderIcons = <CylinderMaterial, BenthyoGlyph>{
    CylinderMaterial.steel: BenthyoGlyph.cylinderSteel,
    CylinderMaterial.aluminum: BenthyoGlyph.cylinderAluminium,
    CylinderMaterial.other: BenthyoGlyph.more,
  };
  static const _currentIcons = <CurrentStrength, BenthyoGlyph>{
    CurrentStrength.none: BenthyoGlyph.none,
    CurrentStrength.light: BenthyoGlyph.currentLight,
    CurrentStrength.moderate: BenthyoGlyph.currentModerate,
    CurrentStrength.strong: BenthyoGlyph.currentStrong,
  };
  static const _surgeIcons = <SurgeStrength, BenthyoGlyph>{
    SurgeStrength.light: BenthyoGlyph.surgeLight,
    SurgeStrength.moderate: BenthyoGlyph.surgeModerate,
    SurgeStrength.strong: BenthyoGlyph.surgeStrong,
  };
  static const _skyIcons = <SkyCondition, BenthyoGlyph>{
    SkyCondition.clear: BenthyoGlyph.skyClear,
    SkyCondition.partlyCloudy: BenthyoGlyph.skyPartly,
    SkyCondition.overcast: BenthyoGlyph.skyOvercast,
    SkyCondition.rain: BenthyoGlyph.skyRain,
    SkyCondition.fog: BenthyoGlyph.skyFog,
  };
  static const _windIcons = <WindStrength, BenthyoGlyph>{
    WindStrength.none: BenthyoGlyph.none,
    WindStrength.light: BenthyoGlyph.windLight,
    WindStrength.moderate: BenthyoGlyph.windModerate,
    WindStrength.strong: BenthyoGlyph.windStrong,
  };
  static const _suitIcons = <SuitType, BenthyoGlyph>{
    SuitType.none: BenthyoGlyph.none,
    SuitType.shorty: BenthyoGlyph.suitShorty,
    SuitType.wetsuit3mm: BenthyoGlyph.suitWetsuit,
    SuitType.wetsuit5mm: BenthyoGlyph.suitWetsuit,
    SuitType.wetsuit7mm: BenthyoGlyph.suitWetsuit,
    SuitType.semidry: BenthyoGlyph.suitSemiDry,
    SuitType.drysuit: BenthyoGlyph.suitDry,
  };
  static const _weightFeelIcons = <WeightFeel, BenthyoGlyph>{
    WeightFeel.light: BenthyoGlyph.weightLight,
    WeightFeel.good: BenthyoGlyph.weightGood,
    WeightFeel.heavy: BenthyoGlyph.weightHeavy,
  };
  static const _feelIcons = <int, BenthyoGlyph>{
    1: BenthyoGlyph.feel1,
    2: BenthyoGlyph.feel2,
    3: BenthyoGlyph.feel3,
    4: BenthyoGlyph.feel4,
    5: BenthyoGlyph.feel5,
    6: BenthyoGlyph.feel6,
  };
  static const _metricTankValues = [8.0, 10.0, 11.0, 12.0, 13.5, 15.0, 18.0];
  static const _imperialTankValues = [40.0, 50.0, 63.0, 80.0, 100.0, 120.0];
  static final _metricWaterTemps = List.generate(29, (i) => i + 4); // 4–32 °C
  static final _metricAirTemps = List.generate(46, (i) => i - 5); // -5-40 C
  static final _imperialAirTemps = List.generate(82, (i) => i + 23); // 23-104 F
  static final _metricWeightValues = List.generate(24, (i) => i + 1); // 1-24 kg
  static final _imperialWeightValues =
      List.generate(52, (i) => i + 2); // 2-53 lb
  static final _imperialWaterTemps =
      List.generate(52, (i) => i + 39); // 39–90 °F
  static final _metricTankPressures =
      List.generate(19, (i) => 50 + i * 10); // 50–230 bar
  static final _imperialTankPressures =
      List.generate(28, (i) => 700 + i * 100); // 700–3400 psi

  @override
  void initState() {
    super.initState();
    final log = widget.initialLog;
    if (log == null) {
      _siteId = widget.initialSiteId;
      // Opened from a site ("Log a dive"): the id arrives without a name, so
      // step 2 would read "Optional" for a site that is already chosen.
      if (_siteId != null) unawaited(_loadInitialSiteName(_siteId!));
      _prefillBuddy();
      return;
    }

    // Editing opens on the first field step; the kind is already recorded.
    _step = 1;
    _trainingIntroSeen = true;

    _diveDate = dateOnly(log.diveDate);
    _siteId = log.diveSiteId;
    // The log carries the site's name, so the field never waits for a lookup.
    _siteName = log.siteName;
    _diveType = log.diveType;
    _gasMix = log.gasMix;
    _current = log.currentStrength;
    _maxDepthM = log.maxDepthM;
    _durationMin = log.durationMin;
    _visibilityM = log.visibilityM ?? 15;
    _rating = log.rating;
    _diveNumber = log.diveNumber;
    _avgDepthM = log.avgDepthM;
    _entryTime = log.entryTime == null
        ? null
        : TimeOfDay.fromDateTime(log.entryTime!.toLocal());
    _exitTime = log.exitTime == null
        ? null
        : TimeOfDay.fromDateTime(log.exitTime!.toLocal());
    _entryLat = log.entryLat;
    _entryLng = log.entryLng;
    _exitLat = log.exitLat;
    _exitLng = log.exitLng;
    _tankStartBar = log.tankStartBar;
    _tankEndBar = log.tankEndBar;
    _tankSizeL = log.tankSizeL;
    _waterTempSurfaceC = log.waterTempSurfaceC;
    _waterTempBottomC = log.waterTempBottomC;
    _surge = log.surgeStrength;
    _waterEntry = log.waterEntry;
    _waterType = log.waterType;
    _bodyOfWater = log.bodyOfWater;
    _weightFeel = log.weightFeel;
    _cylinderMaterial = log.cylinderMaterial;
    _o2Pct = log.o2Pct;
    _n2Pct = log.n2Pct;
    _hePct = log.hePct;
    _operatorId = log.operatorId;
    _logKind = log.logKind;
    _courseId = log.trainingCourseId;
    if (log.logKind == LogKind.training) _loadTraining(log);
    _sky = log.sky;
    _airTempC = log.airTempC;
    _wind = log.windStrength;
    _swellM = log.swellM;
    _suit = log.suitType;
    _weightKg = log.weightKg;
    _gearItemIds.addAll(log.gearItemIds);
    _buddyController.text = log.buddyName ?? '';

    // The form stores feel as the first notes line; peel it back off.
    final notes = log.notes ?? '';
    final feelMatch = RegExp(r'^Feel: (.+)\n?').firstMatch(notes);
    if (feelMatch != null) {
      final index = _feelLabels.indexOf(feelMatch.group(1)!);
      if (index >= 0) _feelLevel = index + 1;
      _notesController.text =
          notes.replaceFirst(feelMatch.group(0)!, '').trim();
    } else {
      _notesController.text = notes;
    }
  }

  @override
  void dispose() {
    _buddyController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Most divers dive with the same buddy: carry the last one forward rather
  /// than making them retype the name on every log.
  Future<void> _prefillBuddy() async {
    try {
      final logs = await ref.read(diveLogsProvider.future);
      for (final log in logs) {
        final name = log.buddyName?.trim();
        if (name != null && name.isNotEmpty) {
          if (mounted) _buddyController.text = name;
          return;
        }
      }
    } catch (_) {
      // Offline and no cache: leave the field empty.
    }
  }

  /// Resolves the site a "Log a dive" tap handed us, so the field shows its
  /// name instead of "Optional".
  Future<void> _loadInitialSiteName(String id) async {
    try {
      final site = await ref.read(diveSiteProvider(id).future);
      if (site != null && mounted) setState(() => _siteName = site.name);
    } catch (_) {
      // Offline: the id is still saved, the label fills in when the site does.
    }
  }

  /// Editing a training dive: pull its course name and saved checklist so the
  /// form shows what was logged, not an empty catalogue.
  Future<void> _loadTraining(DiveLog log) async {
    try {
      if (log.trainingCourseId != null) {
        final courses = await ref.read(trainingCoursesProvider.future);
        if (!mounted) return;
        _courseName = courses
            .where((c) => c.id == log.trainingCourseId)
            .firstOrNull
            ?.name;
      }
      final saved = await ref.read(diveLogSkillsProvider(log.id).future);
      if (!mounted) return;
      setState(() {
        _skills
          ..clear()
          ..addAll(
            saved.map(
              (s) => DiveLogSkillInput(
                skillId: s.skillId,
                name: s.skillName,
                completed: s.completed,
              ),
            ),
          );
      });
    } catch (_) {
      // Offline: the checklist will fill in when the providers refresh.
    }
  }

  Future<void> _pickCourse() async {
    final courses = await ref
        .read(trainingCoursesProvider.future)
        .catchError((_) => const <TrainingCourse>[]);
    if (!mounted) return;
    final picked = await showOptionSheet<String>(
      context: context,
      title: 'Course',
      options: courses.map((c) => c.id).toList(),
      selected: _courseId,
      labelBuilder: (id) => courses.firstWhere((c) => c.id == id).name,
    );
    if (picked == null || picked == _courseId) return;

    // A new course brings its own checklist; the diver's edits start from it.
    var catalogue = const <TrainingSkill>[];
    try {
      catalogue = await ref.read(trainingSkillsProvider(picked).future);
    } catch (_) {
      // No checklist offline; the diver can still add skills by hand.
    }
    if (!mounted) return;
    setState(() {
      _courseId = picked;
      _courseName = courses.firstWhere((c) => c.id == picked).name;
      _skills
        ..clear()
        ..addAll(
          catalogue.map(
            (s) => DiveLogSkillInput(skillId: s.id, name: s.name),
          ),
        );
    });
  }

  void _toggleSkill(int index) {
    final s = _skills[index];
    setState(() {
      _skills[index] = DiveLogSkillInput(
        skillId: s.skillId,
        name: s.name,
        completed: !s.completed,
      );
    });
  }

  Future<void> _addCustomSkill() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).colorScheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        title: const Text('Add a skill'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'e.g. Buoyancy control'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    setState(() => _skills.add(DiveLogSkillInput(name: name)));
  }

  Future<void> _pickDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: _diveDate,
      firstDate: DateTime(1970),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _diveDate = dateOnly(picked));
  }

  Future<void> _pickSite() async {
    FocusManager.instance.primaryFocus?.unfocus();
    // The catalogue is 36k sites, far past the 1000-row REST page: the old
    // capped dropdown only offered the alphabetical head. The shared sheet
    // searches the whole table.
    if (_siteId != null) {
      const clear = '__clear__';
      final picked = await showOptionSheet<String>(
        context: context,
        title: 'Dive site',
        options: const ['__search__', clear],
        // No pre-selected row: the site is already set, and marking "Search
        // the catalogue" as chosen read as if that were the answer.
        selected: null,
        labelBuilder: (v) =>
            v == clear ? 'Remove site' : 'Search the catalogue',
      );
      if (picked == null) return;
      if (picked == clear) {
        setState(() {
          _siteId = null;
          _siteName = null;
        });
        return;
      }
    }
    if (!mounted) return;
    final site = await SitePickerSheet.pick(context);
    if (site == null) return;
    setState(() {
      _siteId = site.id;
      _siteName = site.name;
    });
  }

  /// The dive centre is picked by name over the whole directory (7k+ imported
  /// centres), not from the handful of hand-entered rows the old option sheet
  /// offered.
  Future<void> _pickOperator() async {
    final picked = await OperatorPickerSheet.pick(context);
    if (picked == null) return;
    setState(() {
      _operatorId = picked.id;
      _operatorName = picked.name;
    });
  }

  /// Entry/exit GPS is not always taken at the water: a diver logging later
  /// can pin the site or centre they dived, or type the coordinates.
  Future<void> _pickGps({required bool entry}) async {
    final current = entry ? _entryLat : _exitLat;
    final hasPoint = current != null;
    const gps = '__gps__';
    const site = '__site__';
    const centre = '__centre__';
    const manual = '__manual__';
    const clear = '__clear__';
    final picked = await showOptionSheet<String>(
      context: context,
      title: entry ? 'Entry GPS' : 'Exit GPS',
      options: [
        gps,
        site,
        centre,
        manual,
        if (hasPoint) clear,
      ],
      labelBuilder: (v) => switch (v) {
        gps => 'Use my current location',
        site => 'Use a dive site',
        centre => 'Use a dive centre',
        manual => 'Enter coordinates',
        _ => 'Clear',
      },
    );
    if (picked == null || !mounted) return;

    if (picked == gps) {
      await _captureGps(entry: entry);
      return;
    }
    if (picked == site) {
      final site = await SitePickerSheet.pick(context);
      if (site == null || !mounted) return;
      _setGps(entry, site.location.latitude, site.location.longitude);
      return;
    }
    if (picked == centre) {
      final centre = await OperatorPickerSheet.pick(context);
      if (centre == null || !mounted) return;
      _setGps(entry, centre.location.latitude, centre.location.longitude);
      return;
    }
    if (picked == manual) {
      await _enterGpsManually(entry: entry);
      return;
    }
    _setGps(entry, null, null);
  }

  void _setGps(bool entry, double? lat, double? lng) {
    setState(() {
      if (entry) {
        _entryLat = lat;
        _entryLng = lng;
      } else {
        _exitLat = lat;
        _exitLng = lng;
      }
    });
  }

  Future<void> _enterGpsManually({required bool entry}) async {
    final latController = TextEditingController(
      text: (entry ? _entryLat : _exitLat)?.toStringAsFixed(5) ?? '',
    );
    final lngController = TextEditingController(
      text: (entry ? _entryLng : _exitLng)?.toStringAsFixed(5) ?? '',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    final values = await showDialog<(double, double)>(
      context: context,
      builder: (ctx) {
        String? error;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            backgroundColor: Theme.of(ctx).colorScheme.surfaceContainerHighest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            title: Text(entry ? 'Entry coordinates' : 'Exit coordinates'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: latController,
                  keyboardType:
                      const TextInputType.numberWithOptions(signed: true),
                  decoration: const InputDecoration(labelText: 'Latitude'),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: lngController,
                  keyboardType:
                      const TextInputType.numberWithOptions(signed: true),
                  decoration: const InputDecoration(labelText: 'Longitude'),
                ),
                if (error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    error!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final lat = double.tryParse(latController.text.trim());
                  final lng = double.tryParse(lngController.text.trim());
                  if (lat == null ||
                      lng == null ||
                      lat.abs() > 90 ||
                      lng.abs() > 180) {
                    setDialogState(
                      () => error =
                          'Enter a latitude -90..90 and longitude -180..180.',
                    );
                    return;
                  }
                  Navigator.pop(ctx, (lat, lng));
                },
                child: const Text('Save'),
              ),
            ],
          ),
        );
      },
    );
    latController.dispose();
    lngController.dispose();
    if (values == null || !mounted) return;
    _setGps(entry, values.$1, values.$2);
  }

  Future<void> _pickDepth({
    required String title,
    required List<int> values,
    required double current,
    required ValueChanged<double> onChanged,
  }) async {
    final units = ref.read(unitsProvider);
    // Keep a value outside the presets (e.g. an imported 22 m depth)
    // selectable instead of silently resetting it.
    final display = units.displayDepth(current);
    final options = <int>{...values, display}.toList()..sort();
    final picked = await showWheelPickerSheet<int>(
      context: context,
      title: title,
      unit: units.isMetric ? 'Meters' : 'Feet',
      values: options,
      initialValue: display,
      labelBuilder: (v) => '$v',
    );
    if (picked != null) onChanged(units.depthFromDisplay(picked));
  }

  Future<void> _pickOptional({
    required String title,
    required String unit,
    required List<int> values,
    required double? currentMetric,
    required int Function(double metric) toDisplay,
    required double Function(int display) fromDisplay,
    required ValueChanged<double?> onChanged,
  }) async {
    final current = currentMetric == null ? null : toDisplay(currentMetric);
    final options = <int>{...values, if (current != null) current}.toList()
      ..sort();
    final picked = await showWheelPickerSheet<int>(
      context: context,
      title: title,
      unit: unit,
      values: [0, ...options],
      initialValue: current ?? 0,
      labelBuilder: (v) => v == 0 ? '—' : '$v',
    );
    if (picked != null) {
      onChanged(picked == 0 ? null : fromDisplay(picked));
    }
  }

  /// A question answered by picking one card, PADI-style. When [noneLabel] is
  /// set a leading "not recorded" card clears the answer.
  Widget _cards<T>({
    required String title,
    String? help,
    String? noneLabel,
    required List<T> values,
    required Map<T, BenthyoGlyph> icons,
    required T? selected,
    required String Function(T) labelBuilder,
    required ValueChanged<T?> onChanged,
  }) {
    return ChoiceCards<T>(
      title: title,
      help: help,
      selected: selected,
      columns: 3,
      noneLabel: noneLabel,
      onNone: noneLabel == null ? null : () => onChanged(null),
      options: [
        for (final value in values)
          ChoiceCardOption(
            value: value,
            label: labelBuilder(value),
            glyph: icons[value] ?? BenthyoGlyph.more,
          ),
      ],
      onSelected: onChanged,
    );
  }

  Widget _valueCards(List<ValueCardOption> options, {int columns = 3}) =>
      ValueCards(options: options, columns: columns);

  /// Wheel picker over whole percents, for the breathing-gas fractions.
  Future<void> _pickGasPercent({
    required String title,
    required double? currentMetric,
    required ValueChanged<double?> onChanged,
  }) async {
    final values = List.generate(101, (i) => i.toDouble());
    final picked = await showWheelPickerSheet<double>(
      context: context,
      title: title,
      unit: 'Percent',
      values: [0, ...values],
      initialValue: currentMetric ?? 0,
      labelBuilder: (v) => v == 0 ? '—' : '${_formatPercent(v)}%',
    );
    if (picked != null) onChanged(picked == 0 ? null : picked);
  }

  String _formatPercent(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// Swell is recorded in half-metre steps, which the int wheel pickers used
  /// for pressure and temperature cannot express.
  Future<void> _pickSwell() async {
    final units = ref.read(unitsProvider);
    final metric = [0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0];
    final imperial = [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0, 13.0];
    final values = units.isMetric ? metric : imperial;
    final current = _swellM == null
        ? 0.0
        : (units.isMetric ? _swellM! : _swellM! * 3.28084);
    final nearest = values.reduce(
      (a, b) => (a - current).abs() <= (b - current).abs() ? a : b,
    );
    final picked = await showWheelPickerSheet<double>(
      context: context,
      title: 'Swell',
      unit: units.isMetric ? 'Metres' : 'Feet',
      values: values,
      initialValue: nearest,
      labelBuilder: (v) => v == 0
          ? '-'
          : '${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1)} '
              '${units.isMetric ? 'm' : 'ft'}',
    );
    if (picked == null) return;
    setState(
      () => _swellM =
          picked == 0 ? null : (units.isMetric ? picked : picked / 3.28084),
    );
  }

  Future<void> _pickTime({required bool entry}) async {
    final current = entry ? _entryTime : _exitTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: current ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked == null) return;
    setState(() {
      if (entry) {
        _entryTime = picked;
      } else {
        _exitTime = picked;
      }
    });
  }

  DateTime? _onDiveDate(TimeOfDay? time) {
    if (time == null) return null;
    return DateTime(
      _diveDate.year,
      _diveDate.month,
      _diveDate.day,
      time.hour,
      time.minute,
    );
  }

  String _formatTime(TimeOfDay? time) {
    if (time == null) return 'Optional';
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  /// The GPS point is taken on demand, at the surface: the diver taps it as
  /// they enter and again as they climb out. That is what makes the site's
  /// suggested entry marker real (migration 109).
  Future<void> _captureGps({required bool entry}) async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content:
                  Text('Location permission is needed to record the point.'),
            ),
          );
        }
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      setState(() {
        if (entry) {
          _entryLat = position.latitude;
          _entryLng = position.longitude;
        } else {
          _exitLat = position.latitude;
          _exitLng = position.longitude;
        }
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not get a GPS fix. Try again in the open.'),
          ),
        );
      }
    }
  }

  String _gpsLabel(double? lat, double? lng) => lat == null || lng == null
      ? 'Optional'
      : '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';

  Future<void> _submit() async {
    final validation = validateDiveLogInput(
      diveDate: _diveDate,
      maxDepthM: _maxDepthM,
      durationMin: _durationMin,
      avgDepthM: _avgDepthM,
      rating: _rating,
      tankStartBar: _tankStartBar,
      tankEndBar: _tankEndBar,
    );

    if (!validation.isValid) {
      setState(() {
        _errors = validation.errors;
        // The messages sit on the last step; show them.
        _step = _lastStep;
      });
      return;
    }

    // A visitor may log a dive before there is an account: keep it on this
    // device and offer to attach it to one. Nothing is posted yet.
    if (ref.read(currentUserProvider) == null) {
      await _saveGuestDraft();
      return;
    }

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() {
      _loading = true;
      _errors = {};
    });

    try {
      final input = _buildInput();

      final repository = ref.read(diveLogsRepositoryProvider);
      final isOnline = await ref.read(isOnlineProvider.future);
      final editing = widget.initialLog;

      if (editing != null) {
        await repository.update(
          userId: user.id,
          id: editing.id,
          input: input,
          isOnline: isOnline,
        );
        // The checklist lives in its own table, so it is written after the
        // log row. Always called online: an empty list clears the checklist
        // when a dive is switched back to recreational.
        // shortcut: offline skill edits are dropped; queue them if training
        // dives and offline entry become common together.
        if (isOnline) {
          await ref
              .read(trainingRepositoryProvider)
              .saveSkills(editing.id, input.skills);
          // No longer a training dive: drop the verification too, or the old
          // QR code would still let an instructor verify a leisure dive.
          if (input.logKind != LogKind.training) {
            await ref
                .read(trainingRepositoryProvider)
                .clearVerification(editing.id);
          }
        }
        ref.invalidate(diveLogsProvider);
        ref.invalidate(diveLogProvider(editing.id));
        ref.invalidate(diveLogSkillsProvider(editing.id));
        ref.invalidate(diveLogVerificationProvider(editing.id));
        AppSound.play(SoundMoment.success);
        if (!mounted) return;
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/dive-logs/${editing.id}');
        }
        return;
      }

      final created = await repository.create(
        userId: user.id,
        input: input,
        isOnline: isOnline,
      );
      // created.syncedAt is set only when the row actually reached the server.
      if (input.logKind == LogKind.training &&
          isOnline &&
          created.syncedAt != null) {
        await ref
            .read(trainingRepositoryProvider)
            .saveSkills(created.id, input.skills);
      }
      ref.invalidate(diveLogsProvider);
      if (!mounted) return;
      AppSound.play(SoundMoment.success);
      await showSounding(
        context,
        depthM: _maxDepthM.round(),
        units: ref.read(unitsProvider),
      );
      if (!mounted) return;
      // A training dive has one more step: send it to an instructor. Only
      // possible online; an offline draft goes to the log and waits there.
      final readyToSubmit = input.logKind == LogKind.training &&
          isOnline &&
          created.syncedAt != null;
      context.go(
        readyToSubmit ? '/dive-logs/${created.id}/submit' : '/dive-logs',
      );
    } catch (e) {
      AppSound.play(SoundMoment.error);
      // Keep the raw exception out of the diver's face; the entry is not lost.
      debugPrint('dive log submit failed: $e');
      setState(
        () => _errors = {
          'general': "Couldn't save this dive. Your entries are still here — "
              'check your connection and try again.',
        },
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  DiveLogCreateInput _buildInput() {
    final feelNote = 'Feel: ${_feelLabels[_feelLevel - 1]}';
    final userNotes = _notesController.text.trim();
    // A diver who logged their earlier dives on paper keeps counting from
    // there: the next number is the paper count plus everything in Benthyo.
    final paper =
        ref.read(paperLogbookProvider).valueOrNull ?? PaperLogbook.empty;
    final logged = ref.read(userProfileProvider).valueOrNull?.totalDives ?? 0;
    final carriedNumber = _diveNumber ??
        (!widget.isEditing && paper.priorDives > 0
            ? paper.priorDives + logged + 1
            : null);
    return DiveLogCreateInput(
      diveDate: _diveDate,
      diveSiteId: _siteId,
      operatorId: _operatorId,
      diveNumber: carriedNumber,
      diveType: _diveType,
      entryTime: _onDiveDate(_entryTime),
      exitTime: _onDiveDate(_exitTime),
      entryLat: _entryLat,
      entryLng: _entryLng,
      exitLat: _exitLat,
      exitLng: _exitLng,
      maxDepthM: _maxDepthM,
      avgDepthM: _avgDepthM,
      durationMin: _durationMin,
      waterTempSurfaceC: _waterTempSurfaceC,
      waterTempBottomC: _waterTempBottomC,
      visibilityM: _visibilityM,
      currentStrength: _current,
      surgeStrength: _surge,
      waterEntry: _waterEntry,
      waterType: _waterType,
      bodyOfWater: _bodyOfWater,
      airTempC: _airTempC,
      sky: _sky,
      windStrength: _wind,
      swellM: _swellM,
      suitType: _suit,
      weightKg: _weightKg,
      weightFeel: _weightFeel,
      gearItemIds: _gearItemIds.toList(),
      tankStartBar: _tankStartBar,
      tankEndBar: _tankEndBar,
      tankSizeL: _tankSizeL,
      cylinderMaterial: _cylinderMaterial,
      gasMix: _gasMix,
      o2Pct: _o2Pct,
      n2Pct: _n2Pct,
      hePct: _hePct,
      buddyName: _buddyController.text.trim().isEmpty
          ? null
          : _buddyController.text.trim(),
      notes: userNotes.isEmpty ? feelNote : '$feelNote\n$userNotes',
      rating: _rating,
      logKind: _logKind,
      trainingCourseId: _logKind == LogKind.training ? _courseId : null,
      skills: _logKind == LogKind.training ? List.of(_skills) : const [],
    );
  }

  /// Keeps a dive logged before sign-up on this device. The first account to
  /// sign in claims it (see `guestDraftAdopterProvider`).
  Future<void> _saveGuestDraft() async {
    final id = const Uuid().v4();
    await GuestDiveDrafts.add(
      // No owner yet and not synced: this is a payload waiting for an account.
      _buildInput().toPayload('', id, synced: false)..remove('user_id'),
    );
    if (!mounted) return;
    await showSpringBottomSheet<void>(
      context: context,
      builder: (_) => const _GuestDraftSheet(),
    );
  }

  /// True once the diver has moved past the first step of a new log: closing
  /// now would silently discard everything typed. Editing is exempt.
  bool get _hasUnsavedInput => !widget.isEditing && _step > 0;

  Future<void> _onPopInvoked(bool didPop, Object? result) async {
    if (didPop) return;
    final discard = await showAppConfirmDialog(
      context,
      title: 'Discard this dive?',
      message: 'The fields you filled in will be lost.',
      confirmLabel: 'Discard',
      cancelLabel: 'Keep editing',
      destructive: true,
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isGuest = ref.watch(currentUserProvider) == null;
    final units = ref.watch(unitsProvider);
    final paper =
        ref.watch(paperLogbookProvider).valueOrNull ?? PaperLogbook.empty;
    final loggedDives =
        ref.watch(userProfileProvider).valueOrNull?.totalDives ?? 0;
    final nextDiveNumber = paper.priorDives + loggedDives + 1;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: !_hasUnsavedInput,
      onPopInvokedWithResult: _onPopInvoked,
      child: AppScaffold(
        title: widget.isEditing ? 'Edit Dive' : 'Add Dive',
        body: _logKind == LogKind.training && !_trainingIntroSeen
            ? SingleChildScrollView(
                child: TrainingIntroStep(
                  onNext: () => setState(() => _trainingIntroSeen = true),
                ),
              )
            : Column(
                children: [
                  _StepBar(
                    step: _step,
                    titles: _stepTitles,
                    onTap: (i) => setState(() => _step = i),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isGuest) const _GuestNotice(),
                          if (_step == 0)
                            _KindStep(
                              kind: _logKind,
                              onPick: (kind) => setState(() {
                                _logKind = kind;
                                if (kind == LogKind.recreational) {
                                  // Course and checklist belong to a training dive.
                                  _courseId = null;
                                  _courseName = null;
                                  _skills.clear();
                                }
                                _step = 1;
                              }),
                            ),
                          if (_step == 1) ...[
                            const SectionHeader(title: 'Basics'),
                            _FormRow(
                              label: 'Date',
                              value:
                                  '${_diveDate.year}-${_diveDate.month.toString().padLeft(2, '0')}-${_diveDate.day.toString().padLeft(2, '0')}',
                              onTap: _pickDate,
                            ),
                            _FormRow(
                              label: 'Site',
                              value: _siteName ?? 'Optional',
                              onTap: () => _pickSite(),
                            ),
                            // The dive centre is who took the diver out, which is not
                            // the same as the site. PADI's form has it; the column was
                            // here but the form never offered it.
                            _FormRow(
                              label: 'Dive center',
                              value: _operatorName ?? 'Optional',
                              onTap: _pickOperator,
                            ),
                            _FormRow(
                              label: 'Log type',
                              value: _logKind.label,
                              onTap: () async {
                                final picked = await showOptionSheet<LogKind>(
                                  context: context,
                                  title: 'Log type',
                                  options: LogKind.values,
                                  selected: _logKind,
                                  labelBuilder: (k) => k.label,
                                );
                                if (picked == null || picked == _logKind)
                                  return;
                                setState(() {
                                  _logKind = picked;
                                  if (picked == LogKind.recreational) {
                                    // Course and checklist belong to a training dive.
                                    _courseId = null;
                                    _courseName = null;
                                    _skills.clear();
                                  }
                                });
                              },
                            ),
                            if (_logKind == LogKind.training)
                              _FormRow(
                                label: 'Course',
                                value: _courseName ?? 'Select a course',
                                onTap: _pickCourse,
                              ),
                          ],
                          if (_step == 2) ...[
                            const SectionHeader(title: 'The dive'),
                            _cards<DiveType>(
                              title: 'Type of dive',
                              values: DiveType.values,
                              icons: _diveTypeIcons,
                              selected: _diveType,
                              labelBuilder: (t) => t.label,
                              onChanged: (picked) {
                                if (picked == null || picked == _diveType)
                                  return;
                                setState(() {
                                  _diveType = picked;
                                  if (picked != DiveType.scuba) {
                                    // Gas data does not apply: drop it rather than
                                    // hide values that would sync later.
                                    _gasMix = GasMix.air;
                                    _tankSizeL = null;
                                    _tankStartBar = null;
                                    _tankEndBar = null;
                                    _o2Pct = null;
                                    _n2Pct = null;
                                    _hePct = null;
                                  }
                                });
                              },
                            ),
                            _cards<WaterEntry>(
                              title: 'Water entry',
                              noneLabel: 'Not recorded',
                              values: WaterEntry.values,
                              icons: _entryIcons,
                              selected: _waterEntry,
                              labelBuilder: (v) => v.label,
                              onChanged: (v) => setState(() => _waterEntry = v),
                            ),
                            _FormRow(
                              label: 'Max depth',
                              value: units.depth(_maxDepthM),
                              onTap: () => _pickDepth(
                                title: 'Max depth',
                                values: units.isMetric
                                    ? _metricDepthValues
                                    : _imperialDepthValues,
                                current: _maxDepthM,
                                onChanged: (v) =>
                                    setState(() => _maxDepthM = v),
                              ),
                            ),
                            _FormRow(
                              label: 'Duration',
                              value: '$_durationMin min',
                              onTap: () async {
                                final options = <int>{
                                  ..._durationValues,
                                  _durationMin,
                                }.toList()
                                  ..sort();
                                final picked = await showWheelPickerSheet<int>(
                                  context: context,
                                  title: 'Duration',
                                  unit: 'Minutes',
                                  values: options,
                                  initialValue: _durationMin,
                                  labelBuilder: (v) => '$v',
                                );
                                if (picked != null) {
                                  setState(() => _durationMin = picked);
                                }
                              },
                            ),
                          ],
                          if (_step == 3) ...[
                            const SectionHeader(title: 'Conditions'),
                            _cards<WaterType>(
                              title: 'Water type',
                              noneLabel: 'Not recorded',
                              values: WaterType.values,
                              icons: _waterTypeIcons,
                              selected: _waterType,
                              labelBuilder: (v) => v.label,
                              onChanged: (v) => setState(() => _waterType = v),
                            ),
                            _cards<BodyOfWater>(
                              title: 'Body of water',
                              noneLabel: 'Not recorded',
                              values: BodyOfWater.values,
                              icons: _bodyIcons,
                              selected: _bodyOfWater,
                              labelBuilder: (v) => v.label,
                              onChanged: (v) =>
                                  setState(() => _bodyOfWater = v),
                            ),
                            _valueCards([
                              ValueCardOption(
                                label: 'Visibility',
                                value: units.depth(_visibilityM),
                                glyph: BenthyoGlyph.eye,
                                onTap: () => _pickDepth(
                                  title: 'Visibility',
                                  values: units.isMetric
                                      ? _metricVisibilityValues
                                      : _imperialVisibilityValues,
                                  current: _visibilityM,
                                  onChanged: (v) =>
                                      setState(() => _visibilityM = v),
                                ),
                              ),
                              ValueCardOption(
                                label: 'Waves',
                                value: _swellM == null
                                    ? '—'
                                    : units.waveHeight(_swellM!),
                                glyph: BenthyoGlyph.swell,
                                onTap: _pickSwell,
                              ),
                            ]),
                            if (_diveType == DiveType.scuba)
                              _cards<GasMix>(
                                title: 'Gas mixture',
                                values: GasMix.values,
                                icons: _gasIcons,
                                selected: _gasMix,
                                labelBuilder: (g) => g.label,
                                onChanged: (g) =>
                                    setState(() => _gasMix = g ?? GasMix.air),
                              ),
                            // The mixture percentages only make sense away from plain
                            // air: nitrox is an O2 fraction, trimix adds helium.
                            if (_diveType == DiveType.scuba &&
                                _gasMix != GasMix.air) ...[
                              _FormRow(
                                label: 'Oxygen',
                                value: _o2Pct == null
                                    ? 'Not recorded'
                                    : '${_formatPercent(_o2Pct!)}%',
                                onTap: () => _pickGasPercent(
                                  title: 'Oxygen',
                                  currentMetric: _o2Pct,
                                  onChanged: (v) => setState(() => _o2Pct = v),
                                ),
                              ),
                              _FormRow(
                                label: 'Nitrogen',
                                value: _n2Pct == null
                                    ? 'Not recorded'
                                    : '${_formatPercent(_n2Pct!)}%',
                                onTap: () => _pickGasPercent(
                                  title: 'Nitrogen',
                                  currentMetric: _n2Pct,
                                  onChanged: (v) => setState(() => _n2Pct = v),
                                ),
                              ),
                              _FormRow(
                                label: 'Helium',
                                value: _hePct == null
                                    ? 'Not recorded'
                                    : '${_formatPercent(_hePct!)}%',
                                onTap: () => _pickGasPercent(
                                  title: 'Helium',
                                  currentMetric: _hePct,
                                  onChanged: (v) => setState(() => _hePct = v),
                                ),
                              ),
                            ],
                            _cards<CurrentStrength>(
                              title: 'Current',
                              noneLabel: 'Not recorded',
                              values: CurrentStrength.values,
                              icons: _currentIcons,
                              selected: _current,
                              labelBuilder: (v) => v.label,
                              onChanged: (v) => setState(() => _current = v),
                            ),
                            _cards<SurgeStrength>(
                              title: 'Surge',
                              noneLabel: 'Not recorded',
                              values: SurgeStrength.values,
                              icons: _surgeIcons,
                              selected: _surge,
                              labelBuilder: (v) => v.label,
                              onChanged: (v) => setState(() => _surge = v),
                            ),
                            _cards<SkyCondition>(
                              title: 'Weather',
                              noneLabel: 'Not recorded',
                              values: SkyCondition.values,
                              icons: _skyIcons,
                              selected: _sky,
                              labelBuilder: (v) => v.label,
                              onChanged: (v) => setState(() => _sky = v),
                            ),
                            _valueCards([
                              ValueCardOption(
                                label: 'Air temp',
                                value: _airTempC == null
                                    ? '—'
                                    : units.temperature(_airTempC!),
                                glyph: BenthyoGlyph.tempAir,
                                onTap: () => _pickOptional(
                                  title: 'Air temperature',
                                  unit:
                                      units.isMetric ? 'Celsius' : 'Fahrenheit',
                                  values: units.isMetric
                                      ? _metricAirTemps
                                      : _imperialAirTemps,
                                  currentMetric: _airTempC,
                                  toDisplay: units.displayTemperature,
                                  fromDisplay: units.temperatureFromDisplay,
                                  onChanged: (v) =>
                                      setState(() => _airTempC = v),
                                ),
                              ),
                            ]),
                            _cards<WindStrength>(
                              title: 'Wind',
                              noneLabel: 'Not recorded',
                              values: WindStrength.values,
                              icons: _windIcons,
                              selected: _wind,
                              labelBuilder: (v) => v.label,
                              onChanged: (v) => setState(() => _wind = v),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.md,
                                AppSpacing.sm,
                                AppSpacing.md,
                                AppSpacing.sm,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextField(
                                    controller: _buddyController,
                                    decoration: const InputDecoration(
                                      labelText: 'Buddy (optional)',
                                    ),
                                  ),
                                  // Regular buddies, one tap each — most dives are with
                                  // the same few people.
                                  _BuddyChips(
                                    onPick: (name) =>
                                        _buddyController.text = name,
                                  ),
                                  // A name typed once can become part of the shortlist,
                                  // so the next log offers it as a chip.
                                  Consumer(
                                    builder: (context, ref, _) =>
                                        ValueListenableBuilder<
                                            TextEditingValue>(
                                      valueListenable: _buddyController,
                                      builder: (context, value, __) {
                                        final name = value.text.trim();
                                        final saved = ref
                                                .watch(savedBuddiesProvider)
                                                .valueOrNull ??
                                            const [];
                                        if (name.isEmpty ||
                                            saved.contains(name)) {
                                          return const SizedBox.shrink();
                                        }
                                        return Align(
                                          alignment: Alignment.centerLeft,
                                          child: TextButton.icon(
                                            icon: const Icon(Icons.star_border,
                                                size: 16),
                                            label:
                                                Text('Always dive with $name'),
                                            onPressed: () async {
                                              await saveBuddyName(name);
                                              ref.invalidate(
                                                  savedBuddiesProvider);
                                              ref.invalidate(
                                                  regularBuddiesProvider);
                                            },
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_step == 4) ...[
                            const SectionHeader(title: 'More detail'),
                            _FormRow(
                              label: 'Dive number',
                              value: _diveNumber?.toString() ??
                                  (paper.priorDives > 0 && !widget.isEditing
                                      ? 'Next: $nextDiveNumber'
                                      : 'Optional'),
                              onTap: () async {
                                // Include an imported number above the preset range so
                                // confirming does not reset it.
                                final base = _diveNumber ?? nextDiveNumber;
                                final top = base > 300 ? base : 300;
                                final picked = await showWheelPickerSheet<int>(
                                  context: context,
                                  title: 'Dive number',
                                  values: List.generate(top, (i) => i + 1),
                                  initialValue: base,
                                  labelBuilder: (v) => '$v',
                                );
                                if (picked != null)
                                  setState(() => _diveNumber = picked);
                              },
                            ),
                            _FormRow(
                              label: 'Average depth',
                              value: _avgDepthM == null
                                  ? 'Optional'
                                  : units.depth(_avgDepthM!),
                              onTap: () => _pickOptional(
                                title: 'Average depth',
                                unit: units.isMetric ? 'Meters' : 'Feet',
                                values: units.isMetric
                                    ? _metricDepthValues
                                    : _imperialDepthValues,
                                currentMetric: _avgDepthM,
                                toDisplay: units.displayDepth,
                                fromDisplay: units.depthFromDisplay,
                                onChanged: (v) =>
                                    setState(() => _avgDepthM = v),
                              ),
                            ),
                            _FormRow(
                              label: 'Entry time',
                              value: _formatTime(_entryTime),
                              onTap: () => _pickTime(entry: true),
                            ),
                            _FormRow(
                              label: 'Exit time',
                              value: _formatTime(_exitTime),
                              onTap: () => _pickTime(entry: false),
                            ),
                            _FormRow(
                              label: 'Entry GPS',
                              value: _gpsLabel(_entryLat, _entryLng),
                              onTap: () => _pickGps(entry: true),
                            ),
                            _FormRow(
                              label: 'Exit GPS',
                              value: _gpsLabel(_exitLat, _exitLng),
                              onTap: () => _pickGps(entry: false),
                            ),
                            if (_diveType == DiveType.scuba) ...[
                              _FormRow(
                                label: 'Tank size',
                                value: _tankSizeL == null
                                    ? 'Optional'
                                    : units.volume(_tankSizeL!),
                                onTap: () async {
                                  final presets = units.isMetric
                                      ? _metricTankValues
                                      : _imperialTankValues;
                                  final current = _tankSizeL == null
                                      ? null
                                      : units.displayTank(_tankSizeL!);
                                  final options = <double>{
                                    ...presets,
                                    if (current != null) current,
                                  }.toList()
                                    ..sort();
                                  final picked =
                                      await showWheelPickerSheet<double>(
                                    context: context,
                                    title: 'Tank size',
                                    unit: units.isMetric ? 'Litres' : 'Cu ft',
                                    values: [0.0, ...options],
                                    initialValue: current ?? 0.0,
                                    labelBuilder: (v) => v == 0
                                        ? '—'
                                        : '${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1)} '
                                            '${units.isMetric ? 'L' : 'cu ft'}',
                                  );
                                  if (picked != null) {
                                    setState(
                                      () => _tankSizeL = picked == 0
                                          ? null
                                          : units.tankFromDisplay(picked),
                                    );
                                  }
                                },
                              ),
                              _cards<CylinderMaterial>(
                                title: 'Cylinder',
                                noneLabel: 'Not recorded',
                                values: CylinderMaterial.values,
                                icons: _cylinderIcons,
                                selected: _cylinderMaterial,
                                labelBuilder: (v) => v.label,
                                onChanged: (v) =>
                                    setState(() => _cylinderMaterial = v),
                              ),
                              _valueCards(
                                [
                                  ValueCardOption(
                                    label: 'Start pressure',
                                    value: _tankStartBar == null
                                        ? '—'
                                        : units.pressure(_tankStartBar!),
                                    glyph: BenthyoGlyph.gaugeStart,
                                    onTap: () => _pickOptional(
                                      title: 'Start pressure',
                                      unit: units.isMetric ? 'Bar' : 'PSI',
                                      values: units.isMetric
                                          ? _metricTankPressures
                                          : _imperialTankPressures,
                                      currentMetric: _tankStartBar,
                                      toDisplay: units.displayPressure,
                                      fromDisplay: units.pressureFromDisplay,
                                      onChanged: (v) =>
                                          setState(() => _tankStartBar = v),
                                    ),
                                  ),
                                  ValueCardOption(
                                    label: 'End pressure',
                                    value: _tankEndBar == null
                                        ? '—'
                                        : units.pressure(_tankEndBar!),
                                    glyph: BenthyoGlyph.gaugeEnd,
                                    onTap: () => _pickOptional(
                                      title: 'End pressure',
                                      unit: units.isMetric ? 'Bar' : 'PSI',
                                      values: units.isMetric
                                          ? _metricTankPressures
                                          : _imperialTankPressures,
                                      currentMetric: _tankEndBar,
                                      toDisplay: units.displayPressure,
                                      fromDisplay: units.pressureFromDisplay,
                                      onChanged: (v) =>
                                          setState(() => _tankEndBar = v),
                                    ),
                                  ),
                                ],
                                columns: 2,
                              ),
                            ],
                            _valueCards(
                              [
                                ValueCardOption(
                                  label: 'Surface temp',
                                  value: _waterTempSurfaceC == null
                                      ? '—'
                                      : units.temperature(_waterTempSurfaceC!),
                                  glyph: BenthyoGlyph.tempSurface,
                                  onTap: () => _pickOptional(
                                    title: 'Surface temperature',
                                    unit: units.isMetric
                                        ? 'Celsius'
                                        : 'Fahrenheit',
                                    values: units.isMetric
                                        ? _metricWaterTemps
                                        : _imperialWaterTemps,
                                    currentMetric: _waterTempSurfaceC,
                                    toDisplay: units.displayTemperature,
                                    fromDisplay: units.temperatureFromDisplay,
                                    onChanged: (v) =>
                                        setState(() => _waterTempSurfaceC = v),
                                  ),
                                ),
                                ValueCardOption(
                                  label: 'Bottom temp',
                                  value: _waterTempBottomC == null
                                      ? '—'
                                      : units.temperature(_waterTempBottomC!),
                                  glyph: BenthyoGlyph.tempBottom,
                                  onTap: () => _pickOptional(
                                    title: 'Bottom temperature',
                                    unit: units.isMetric
                                        ? 'Celsius'
                                        : 'Fahrenheit',
                                    values: units.isMetric
                                        ? _metricWaterTemps
                                        : _imperialWaterTemps,
                                    currentMetric: _waterTempBottomC,
                                    toDisplay: units.displayTemperature,
                                    fromDisplay: units.temperatureFromDisplay,
                                    onChanged: (v) =>
                                        setState(() => _waterTempBottomC = v),
                                  ),
                                ),
                              ],
                              columns: 2,
                            ),
                            const SectionHeader(title: 'Exposure & gear'),
                            _cards<SuitType>(
                              title: 'Suit',
                              noneLabel: 'Not recorded',
                              values: SuitType.values,
                              icons: _suitIcons,
                              selected: _suit,
                              labelBuilder: (v) => v.label,
                              onChanged: (v) => setState(() => _suit = v),
                            ),
                            _valueCards(
                              [
                                ValueCardOption(
                                  label: 'Weight',
                                  value: _weightKg == null
                                      ? '—'
                                      : units.weight(_weightKg!),
                                  glyph: BenthyoGlyph.weight,
                                  onTap: () => _pickOptional(
                                    title: 'Lead carried',
                                    unit:
                                        units.isMetric ? 'Kilograms' : 'Pounds',
                                    values: units.isMetric
                                        ? _metricWeightValues
                                        : _imperialWeightValues,
                                    currentMetric: _weightKg,
                                    toDisplay: units.displayWeight,
                                    fromDisplay: units.weightFromDisplay,
                                    onChanged: (v) =>
                                        setState(() => _weightKg = v),
                                  ),
                                ),
                              ],
                              columns: 2,
                            ),
                            _cards<WeightFeel>(
                              title: 'Weight feel',
                              noneLabel: 'Not recorded',
                              values: WeightFeel.values,
                              icons: _weightFeelIcons,
                              selected: _weightFeel,
                              labelBuilder: (v) => v.label,
                              onChanged: (v) => setState(() => _weightFeel = v),
                            ),
                            if (!isGuest)
                              _GearPicker(
                                selected: _gearItemIds,
                                onToggle: (id) => setState(() {
                                  if (!_gearItemIds.remove(id))
                                    _gearItemIds.add(id);
                                }),
                              ),
                            if (_logKind == LogKind.training) ...[
                              const SectionHeader(title: 'Training skills'),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.md,
                                  0,
                                  AppSpacing.md,
                                  AppSpacing.sm,
                                ),
                                child: Text(
                                  _courseName == null
                                      ? 'Pick a course to load its checklist, or add '
                                          'your own skills below.'
                                      : 'Tick what this dive covered. Your instructor '
                                          'sees this list when they verify the dive.',
                                  style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant),
                                ),
                              ),
                              for (var i = 0; i < _skills.length; i++)
                                _SkillCheckbox(
                                  name: _skills[i].name,
                                  completed: _skills[i].completed,
                                  onChanged: (_) => _toggleSkill(i),
                                ),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: _addCustomSkill,
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text('Add a skill'),
                                ),
                              ),
                            ],
                          ],
                          if (_step == 5) ...[
                            const SectionHeader(title: 'Your take'),
                            _cards<int>(
                              title: 'Feeling',
                              help: 'How the dive felt in the water.',
                              values: const [1, 2, 3, 4, 5, 6],
                              icons: _feelIcons,
                              selected: _feelLevel,
                              labelBuilder: (v) => _feelLabels[v - 1],
                              onChanged: (v) =>
                                  setState(() => _feelLevel = v ?? _feelLevel),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.md,
                                AppSpacing.xs,
                                AppSpacing.md,
                                AppSpacing.sm,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'RATING',
                                    style: textTheme.labelMedium?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  _RatingSelector(
                                    rating: _rating,
                                    onChanged: (value) =>
                                        setState(() => _rating = value),
                                  ),
                                ],
                              ),
                            ),
                            const SectionHeader(title: 'Notes'),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                              ),
                              child: TextField(
                                controller: _notesController,
                                maxLines: 4,
                                decoration: const InputDecoration(
                                  labelText: 'Notes (optional)',
                                ),
                              ),
                            ),
                            if (_errors['general'] != null ||
                                _errors['dive_date'] != null) ...[
                              const SizedBox(height: AppSpacing.md),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                ),
                                child: Text(
                                  _errors['general'] ?? _errors['dive_date']!,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: scheme.error,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: scheme.surface,
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Row(
                          children: [
                            if (_step > 0) ...[
                              Expanded(
                                child: AppGhostButton(
                                  label: 'Back',
                                  onTap: _loading
                                      ? null
                                      : () => setState(() => _step = _step - 1),
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              flex: 2,
                              child: AppCta(
                                enabled: !_loading,
                                onTap: _step < _lastStep
                                    ? () => setState(() => _step = _step + 1)
                                    : _submit,
                                label: _loading
                                    ? null
                                    : (_step < _lastStep
                                        ? 'Continue'
                                        : (widget.isEditing
                                            ? 'Save changes'
                                            : 'Add dive log')),
                                child: _loading
                                    ? const SizedBox(
                                        height: 22,
                                        width: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: AppColors.onSignal,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Loads a log then opens the form in edit mode.
class DiveLogEditScreen extends ConsumerWidget {
  const DiveLogEditScreen({super.key, required this.logId});

  final String logId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logAsync = ref.watch(diveLogProvider(logId));
    return logAsync.when(
      loading: () => const AppScaffold(
        title: 'Edit Dive',
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => const AppScaffold(
        title: 'Edit Dive',
        body: Center(
          child: Text(
              "Couldn't load this dive. Check your connection and try again."),
        ),
      ),
      data: (log) => log == null
          ? const AppScaffold(
              title: 'Edit Dive',
              body: EmptyState(
                icon: Icons.scuba_diving_outlined,
                title: 'Dive log not found',
                subtitle: 'This dive is not in your logbook.',
              ),
            )
          : DiveLogCreateScreen(initialLog: log),
    );
  }
}

class _SkillCheckbox extends StatelessWidget {
  const _SkillCheckbox({
    required this.name,
    required this.completed,
    required this.onChanged,
  });

  final String name;
  final bool completed;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SoundToggleRegion(
      child: InkWell(
        onTap: () {
          AppSound.play(SoundMoment.toggle);
          onChanged(!completed);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 2,
          ),
          child: Row(
            children: [
              SoundCheckbox(
                value: completed,
                onChanged: onChanged,
                side: BorderSide(color: scheme.outline),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  name,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormRow extends StatelessWidget {
  const _FormRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 15,
        ),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: ruleOn(context))),
        ),
        child: Row(
          children: [
            Expanded(
              child: Kicker(label, color: ink2On(context)),
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                value,
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: inkOn(context),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 18, color: ink3On(context)),
          ],
        ),
      ),
    );
  }
}

class _RatingSelector extends StatelessWidget {
  const _RatingSelector({required this.rating, required this.onChanged});

  final int? rating;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: List.generate(5, (i) {
        final value = i + 1;
        final selected = rating != null && value <= rating!;
        return Padding(
          padding: const EdgeInsets.only(right: AppSpacing.sm),
          child: Semantics(
            button: true,
            selected: selected,
            label: '$value stars',
            child: InkWell(
              onTap: () => onChanged(value),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected ? scheme.onSurface : null,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: scheme.outline),
                ),
                alignment: Alignment.center,
                child: selected
                    ? Icon(
                        Icons.check,
                        size: 16,
                        color: scheme.surface,
                      )
                    : null,
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// One-tap regular buddies above the log form, sourced from the diver's own
/// log history and buddy chats.
class _BuddyChips extends ConsumerWidget {
  const _BuddyChips({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final buddies = ref.watch(regularBuddiesProvider).valueOrNull ?? const [];
    if (buddies.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          for (final name in buddies.take(6))
            ActionChip(
              label: Text(name),
              avatar: const Icon(Icons.person_outline, size: 16),
              onPressed: () => onPick(name),
            ),
        ],
      ),
    );
  }
}

/// Tells a visitor up front that this dive is not tied to an account yet, so
/// the promise at the bottom of the form is not a surprise.
class _GuestNotice extends StatelessWidget {
  const _GuestNotice();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      padding: const EdgeInsets.all(AppSpacing.sm + 4),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.cloud_off_outlined,
            size: 18,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Not saved to an account yet \u2014 this dive stays on this '
              'device until you sign up.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                    height: 1.4,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown after a visitor saves a dive: it is safe, and one tap attaches it.
class _GuestDraftSheet extends StatelessWidget {
  const _GuestDraftSheet();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Dive saved on this device', style: text.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Create a free account and this dive moves into your logbook '
            '\u2014 nothing to retype.',
            style: text.bodyMedium?.copyWith(height: 1.45),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppCta(
            label: 'Create an account',
            onTap: () => context.go('/register?next=/dive-logs'),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: () => context.go('/login?next=/dive-logs'),
            child: const Text('I already have one'),
          ),
        ],
      ),
    );
  }
}

/// Pick the gear items used on this dive from the diver's own locker.
class _GearPicker extends ConsumerWidget {
  const _GearPicker({required this.selected, required this.onToggle});

  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gearAsync = ref.watch(gearItemsProvider);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('GEAR', style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: AppSpacing.xs),
          gearAsync.when(
            loading: () => const SizedBox(height: 32),
            error: (_, __) => Text(
              'Your gear locker could not be loaded.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: muted,
                  ),
            ),
            data: (items) {
              if (items.isEmpty) {
                return TextButton(
                  onPressed: () => context.push('/gear'),
                  child: const Text('Add gear to your locker to tag this dive'),
                );
              }
              // Ids of gear deleted since the dive are dropped, not shown raw.
              return Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: items
                    .map(
                      (item) => SoundToggleRegion(
                        child: FilterChip(
                          label: Text(item.name),
                          selected: selected.contains(item.id),
                          onSelected: (_) {
                            AppSound.play(SoundMoment.toggle);
                            onToggle(item.id);
                          },
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Step 1 of the form: the kind of dive, asked before anything else. PADI's
/// logbook splits a training dive from a fun dive here because a training dive
/// adds a course and its skills checklist.
class _KindStep extends StatelessWidget {
  const _KindStep({required this.kind, required this.onPick});

  final LogKind kind;
  final ValueChanged<LogKind> onPick;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('What kind of dive was it?', style: textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'A training dive carries a course and a skills checklist your '
            'instructor verifies. A recreational dive does not.',
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _KindCard(
            selected: kind == LogKind.recreational,
            glyph: BenthyoGlyph.diveScuba,
            title: 'Recreational',
            subtitle: 'A fun dive, on your own or with a centre',
            onTap: () => onPick(LogKind.recreational),
          ),
          const SizedBox(height: AppSpacing.sm),
          _KindCard(
            selected: kind == LogKind.training,
            glyph: BenthyoGlyph.course,
            title: 'Training',
            subtitle: 'A course dive, signed off by your instructor',
            onTap: () => onPick(LogKind.training),
          ),
        ],
      ),
    );
  }
}

class _KindCard extends StatelessWidget {
  const _KindCard({
    required this.selected,
    required this.glyph,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final BenthyoGlyph glyph;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: selected
          ? scheme.primaryContainer.withValues(alpha: 0.5)
          : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outline,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              BenthyoIcon(glyph: glyph, size: 26, color: scheme.onSurface),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: 20,
                color: selected ? scheme.primary : scheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Progress across the form's steps. Segments are tappable so a diver can jump
/// back to a field without pressing Back repeatedly.
class _StepBar extends StatelessWidget {
  const _StepBar({
    required this.step,
    required this.titles,
    required this.onTap,
  });

  final int step;
  final List<String> titles;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (var i = 0; i < titles.length; i++) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () => onTap(i),
                    child: Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: i <= step
                            ? AppColors.deep
                            : AppColors.deep.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
                if (i < titles.length - 1) const SizedBox(width: 5),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                'Step ${step + 1} of ${titles.length}',
                style: textTheme.labelSmall?.copyWith(color: ink3On(context)),
              ),
              const Spacer(),
              Text(
                titles[step],
                style: textTheme.labelMedium?.copyWith(
                  color: inkOn(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
