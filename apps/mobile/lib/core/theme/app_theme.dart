import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Numbers that must line up (depths, counts, distances, GPS) wear JetBrains
/// Mono: the mockups set every figure in it so a column of telemetry reads as
/// an instrument, not as prose.
final monoFont = GoogleFonts.getFont('JetBrains Mono').fontFamily;

/// Benthyo is a descent: light at the surface, deep water below. REDESIGN/03
/// (Airbnb-led): one sans family (Plus Jakarta Sans) for every text role, one
/// coral action, one mint data hue; JetBrains Mono only for technical numbers.
///
/// [AppColors.ground] is the page; [chartGround] stays the dark instrument
/// material used by the map and the depth panels. Legacy names are kept because
/// screens still reference them: [primary] is the data teal, [accent] the
/// non-action teal used for links and contour lines, [signal] the one coral
/// action. 03 token names map onto these existing names (aliases where 03 has
/// no existing name). Values measured in 03 §1.
class AppColors {
  /// Deliberate literal text sizes remain on chart (dark-water) surfaces and
  /// display overrides: chart labels use bare `TextStyle`s at 9-15 px against
  /// `chartInk`, and display roles are shrunk via `copyWith(fontSize:)`.
  /// Those are exceptions, not drift — do not "tokenise" them into text-theme
  /// roles, which would change size and colour.
  static const mapPanel = Color(0xFFD9E7EC);
  // Surface — light ground (03 §1.1: canvas #FFFFFF, inks unchanged)
  static const ground = Color(0xFFFFFFFF);
  static const raised = Color(0xFFFFFFFF);
  static const ink = Color(0xFF08262E);
  static const ink2 = Color(0xFF42646A);

  /// 03 `muted` text ink (#527378, 5.14 on canvas). The old ink3 hex (#6A8B90,
  /// 3.68) is demoted to the interactive-border role below: as normal text it
  /// fails AA, as a border it passes non-text (3.68).
  static const ink3 = Color(0xFF527378);
  static const muted = ink3;

  /// 03 `outlineInteractive` (light): the only light border allowed to be the
  /// sole boundary of an interactive control (3.68 on canvas).
  static const outlineInteractive = Color(0xFF6A8B90);

  /// 03 `hairline`/`hairlineSoft`: decorative dividers only (1.36/1.19 on
  /// canvas FAIL non-text — never the sole interactive boundary).
  static const rule = Color(0xFFDDDDDD);
  static const hairline = rule;
  static const hairlineSoft = Color(0xFFEBEBEB);
  static const signal = Color(0xFFFF7A55);
  static const onSignal = Color(0xFF10202A);

  /// 03 `accentText` on light: coral darkened in HSL (L 42%) so normal text
  /// passes on canvas (4.92). Never on dark (3.77/3.33 FAIL); on dark the fill
  /// itself is the text accent ([signal], 7.21 on darkGround).
  static const accentText = Color(0xFFD62F00);

  /// 03 `surfaceSoft` (#F7F7F7): insets/filters only, never the sole boundary.
  static const surfaceSoft = Color(0xFFF7F7F7);
  static const water = surfaceSoft;
  static const contour = Color(0xFF9FC3C7);
  static const deep = Color(0xFF0E7C86);
  static const onDeep = Color(0xFFFFFFFF);

  // Premium layer — the same water, used by wave headers and hero covers.
  static const mint = Color(0xFFA8E6DD);
  static const mintInk = Color(0xFF063B3B);
  static const seaGlow = Color(0xFF67E0D2);
  static const navy = Color(0xFF0A5F68);
  static const abyss = Color(0xFF0B3F52);
  static const sun = Color(0xFFF2B632);
  static const seaTop = Color(0xFFE6F8FF);
  static const seaMid = Color(0xFFC3E3EE);
  static const seaHeaderGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [seaTop, seaMid],
  );
  static const deepHeaderGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF12979F), deep, abyss],
  );
  static const darkHeaderGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF0E7C86), Color(0xFF07242F)],
  );

  // Water — dark ground, the chart
  static const darkGround = Color(0xFF00161D);
  static const darkRaised = Color(0xFF05232B);
  static const darkInk = Color(0xFFEAF6F7);
  static const darkInk2 = Color(0xFFA9C7CA);
  static const darkInk3 = Color(0xFF7B9C9F);
  static const darkRule = Color(0xFF16414C);

  /// 03 `outlineInteractiveDark`: interactive border on dark (3.46 on ground,
  /// 3.06 on raised PASS; 2.67 on inset FAIL — there use [darkInk2], 7.98).
  static const outlineInteractiveDark = Color(0xFF3E7280);
  static const darkSignal = Color(0xFFFF7A55);
  static const darkOnSignal = Color(0xFF10202A);
  static const darkWater = Color(0xFF112E36);
  static const darkContour = Color(0xFF2A7F95);

  /// The chart is the same water in light and dark system themes.
  static const chartGround = darkGround;
  static const chartPanel = darkRaised;
  static const chartInset = darkWater;
  static const chartInk = darkInk;
  static const chartInk2 = darkInk2;
  static const chartInk3 = darkInk3;
  static const chartRule = darkRule;
  static const data = Color(0xFF67E0D2);

  /// Cave markers on the chart: a violet reserved for overhead
  /// environments. Caves are rare on the chart, so the hue never becomes
  /// map noise; wreck markers use [signal], everything else [data].
  static const markerCave = Color(0xFF8E5BD0);
  static const onCoral = onSignal;

  // Coral action palette and the status pills of the premium redesign.
  static const coral = signal;
  static const coralDark = Color(0xFFE8603C);
  static const deep2 = Color(0xFF0A5F68);
  static const cyan = Color(0xFF67E0D2);
  static const amber = Color(0xFFF2B632);
  static const lav = Color(0xFF8E5BD0);
  static const sand = Color(0xFFEFEADB);
  static const night = Color(0xFF052430);
  static const ok = Color(0xFF0A6B47);
  static const okBg = Color(0xFFDCF3E8);
  static const warn = Color(0xFF8A5A00);
  static const warnBg = Color(0xFFFCEBD3);
  static const err = Color(0xFFB3261E);
  static const errBg = Color(0xFFFBE2DF);
  static const coralGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFF8A66), signal],
  );
  static const deepCtaGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF12979F), deep],
  );

  /// Depth scale, 0 → 60 m. Dark is deep.
  static const depthScale = <Color>[
    Color(0xFFA8E6DD),
    Color(0xFF6CCBC9),
    Color(0xFF3FB3BD),
    Color(0xFF2A7F95),
    Color(0xFF146B7D),
    Color(0xFF0B3F52),
  ];

  // Legacy names used by the screens.
  static const primary = deep;
  static const accent = deep;
  static const accentDark = data;
  static const backgroundDark = darkGround;
  static const surfaceDark = darkRaised;
  static const surfaceLight = ground;
  static const error = Color(0xFFB3261E);
  static const success = ok;
  static const textSecondary = ink2;
  static const warning = Color(0xFF8A5A00);
  static const info = deep;
  static const oceanShallow = Color(0xFF6CCBC9);
  static const oceanMid = Color(0xFF2A7F95);
  static const oceanDeep = Color(0xFF0B3F52);
  static const oceanAbyss = darkGround;
  static const surfaceDarkHigh = Color(0xFF0B303A);
  static const borderDark = darkRule;

  /// The descent used by hero covers and welcome screens.
  static const oceanGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [seaGlow, deep, abyss],
  );
  static const accentGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [deep, Color(0xFF0E968E)],
  );

  /// Tonal depth scale: shallow contour to abyss. [on] picks the ink that the
  /// mark sits on, because the shallow end is a light aqua.
  static Color depthColor(double meters, {Brightness on = Brightness.light}) {
    final scale = on == Brightness.dark
        ? depthScale
        : const [
            Color(0xFF6CCBC9),
            Color(0xFF3FB3BD),
            Color(0xFF2A7F95),
            Color(0xFF146B7D),
            Color(0xFF0B3F52),
            Color(0xFF062F3D),
          ];
    final i = (meters / 12).floor().clamp(0, scale.length - 1);
    return scale[i];
  }
}

/// Theme-aware secondary inks. The app started with fixed light-theme tokens;
/// on a dark surface `ink2` (#42646A) falls to ~2.5:1 and `ink3` to ~4.4:1.
/// These resolve per theme (including sunlight) so text stays readable in dark.
@immutable
class BenthyoInk extends ThemeExtension<BenthyoInk> {
  const BenthyoInk({required this.ink2, required this.ink3});

  final Color ink2;
  final Color ink3;

  @override
  BenthyoInk copyWith({Color? ink2, Color? ink3}) =>
      BenthyoInk(ink2: ink2 ?? this.ink2, ink3: ink3 ?? this.ink3);

  @override
  BenthyoInk lerp(ThemeExtension<BenthyoInk>? other, double t) {
    if (other is! BenthyoInk) return this;
    return BenthyoInk(
      ink2: Color.lerp(ink2, other.ink2, t) ?? ink2,
      ink3: Color.lerp(ink3, other.ink3, t) ?? ink3,
    );
  }
}

/// Secondary text colour for the current theme. Use these instead of the fixed
/// [AppColors.ink2]/[AppColors.ink3] constants in widgets.
Color ink2On(BuildContext context) =>
    Theme.of(context).extension<BenthyoInk>()?.ink2 ?? AppColors.ink2;

Color ink3On(BuildContext context) =>
    Theme.of(context).extension<BenthyoInk>()?.ink3 ?? AppColors.ink3;

/// Theme-aware surfaces and inks. The fixed salt tokens (raised white, water,
/// the light rule and dark greys) become invisible in the dark theme: a white
/// card keeps light text. Resolve them from the scheme instead — the light
/// theme maps them back to the same salt values.
Color cardOn(BuildContext context) =>
    Theme.of(context).colorScheme.surfaceContainerHighest;
Color groundOn(BuildContext context) => Theme.of(context).colorScheme.surface;
Color ruleOn(BuildContext context) => Theme.of(context).colorScheme.outline;
Color insetOn(BuildContext context) =>
    Theme.of(context).colorScheme.primaryContainer;
Color inkOn(BuildContext context) => Theme.of(context).colorScheme.onSurface;

/// Section-label ink: the mockup's deep teal on the light pages, a light teal
/// on the dark ground (deep2 there is 2.05:1, effectively invisible).
Color kickerOn(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? AppColors.data
        : AppColors.deep2;

/// Interactive borders (fields, ghost buttons): the plain rule is too faint
/// on the dark ground (1.32:1), so dark gets a stronger edge.
Color fieldRuleOn(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? AppColors.outlineInteractiveDark
        : ruleOn(context);

/// Data-card edge: tone-on-tone against the card fill — a quiet hairline, not
/// the interactive outline reserved for fields and buttons.
Color cardRuleOn(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.12)
        : AppColors.ink.withValues(alpha: 0.10);

/// Status inks for text drawn straight on the page: the light-theme status
/// colours fall to ~2.5:1 on the dark ground, so dark gets lighter variants.
/// On the fixed light status pills (okBg/warnBg/errBg) keep the constants.
Color okOn(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF6FD3A8)
        : AppColors.ok;

Color warnOn(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFF2C36B)
        : AppColors.warn;

Color errOn(BuildContext context) => Theme.of(context).colorScheme.error;

class AppSpacing {
  static const minTapTarget = 48.0;
  static const xxs = 4.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;
}

/// REDESIGN/03 §3 radius scale (Airbnb-adapted): primary button/input 8, photo
/// card 14, large panels/sheets/dialogs 20, pills and icon buttons full
/// (circle). Existing names keep working; their values now carry the 03 scale.
/// `md`/`lg`/`list` are the photo-card weight (14), `data`/`xl`/`sheet`/`hero`
/// the panel weight (20).
class AppRadius {
  static const sm = 8.0;
  static const md = 14.0;
  static const lg = 14.0;
  static const xl = 20.0;
  static const list = 14.0;
  static const data = 20.0;
  static const hero = 20.0;
  static const full = 999.0;

  /// Controls: text inputs and the one primary CTA are 8; chips are pills.
  static const field = 8.0;
  static const cta = 8.0;
  static const chip = full;
  static const sheet = 20.0;
}

class AppDurations {
  static const fast = Duration(milliseconds: 150);
  static const base = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 400);
  static const stagger = Duration(milliseconds: 50);
}

class AppCurves {
  static const standard = Curves.easeOutCubic;
  static const emphasized = Curves.easeOutQuart;
  static const spring = Curves.easeOutBack;
}

class AppTheme {
  static TextTheme _textTheme(Brightness brightness, Color ink) {
    final base = brightness == Brightness.dark
        ? ThemeData.dark(useMaterial3: true).textTheme
        : ThemeData.light(useMaterial3: true).textTheme;

    // REDESIGN/03 §2: Plus Jakarta Sans is the only sans family (weights
    // 500/600/700; 400 is never body). Display is modest (28/22/20, tracking
    // −0.01em only ≥20px); existing app sizes 17/15/13 stay, weights migrate
    // 400→500 ("500 is the new 400"). getFont also registers the family with
    // google_fonts so it is loaded; font_preload.dart preloads the weights.
    final jakartaFont = GoogleFonts.getFont('Plus Jakarta Sans').fontFamily;

    final text = base.copyWith(
      displayLarge: base.displayLarge?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: -0.28,
      ),
      displayMedium: base.displayMedium?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.18,
        letterSpacing: -0.22,
      ),
      displaySmall: base.displaySmall?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.18,
        letterSpacing: -0.22,
      ),
      headlineLarge: base.headlineLarge?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.18,
        letterSpacing: -0.22,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: -0.18,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: -0.18,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: -0.18,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 1.25,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 17,
        fontWeight: FontWeight.w500,
        height: 1.45,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        height: 1.45,
      ),
      bodySmall: base.bodySmall?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 1.43,
      ),
      labelLarge: base.labelLarge?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 16,
        fontWeight: FontWeight.w500,
        height: 1.25,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        height: 1.33,
      ),
      labelSmall: base.labelSmall?.copyWith(
        fontFamily: jakartaFont,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.33,
        letterSpacing: 0.2,
      ),
    );

    return text.apply(bodyColor: ink, displayColor: ink);
  }

  static ThemeData _build({
    required Brightness brightness,
    required Color ground,
    required Color raised,
    required Color ink,
    required Color ink2,
    required Color ink3,
    required Color rule,
    required Color accent,
    required Color onAccent,
    required Color deep,
    required Color onDeep,
    required Color water,
    required Color contour,
    required Color error,
    required Color signal,
    required Color onSignal,
    required bool sunlight,
  }) {
    // Interactive boundaries use the measured ≥3:1 tokens (03 §1); the plain
    // `rule` stays the decorative hairline (outlineVariant, dividers).
    // Sunlight keeps its stronger glare rule.
    // Sunlight previously used its `rule` (#AFCACD, 1.73 on white) here:
    // measured below the 3:1 non-text floor for an interactive boundary.
    final interactiveColor = brightness == Brightness.dark
        ? AppColors.outlineInteractiveDark
        : AppColors.outlineInteractive;
    final scheme = ColorScheme.fromSeed(
      seedColor: deep,
      brightness: brightness,
      primary: deep,
      onPrimary: onDeep,
      secondary: accent,
      onSecondary: onAccent,
      tertiary: signal,
      onTertiary: onSignal,
      surface: ground,
      onSurface: ink,
      error: error,
      onError: ground,
    ).copyWith(
      surfaceContainerHighest: raised,
      onSurfaceVariant: ink2,
      outline: interactiveColor,
      outlineVariant: rule,
      primaryContainer: water,
      onPrimaryContainer: ink,
      secondaryContainer: water,
      onSecondaryContainer: ink,
    );

    final textTheme = _textTheme(brightness, ink);
    final buttonHeight = sunlight ? 56.0 : 54.0;
    final stroke = sunlight ? 1.5 : 1.0;
    final interactiveRule = interactiveColor;
    // Inline text actions on light read in the derived accent text (03 §1.2);
    // on dark the ink2 body ink stays (10.34 on darkGround).
    final textButtonColor =
        brightness == Brightness.light ? AppColors.accentText : ink2;
    final controlColor = brightness == Brightness.light ? deep : accent;
    final snackAction = brightness == Brightness.light ? ground : deep;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      // ink2/ink3 resolved per theme, so widgets can read them from context
      // instead of the fixed light tokens (see [BenthyoInk]).
      extensions: [BenthyoInk(ink2: ink2, ink3: ink3)],
      scaffoldBackgroundColor: ground,
      canvasColor: ground,
      textTheme: textTheme,
      primaryTextTheme:
          textTheme.apply(bodyColor: onDeep, displayColor: onDeep),
      appBarTheme: AppBarTheme(
        backgroundColor: ground,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: ink),
        iconTheme: IconThemeData(color: ink),
        actionsIconTheme: IconThemeData(color: ink),
        systemOverlayStyle: (brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent),
      ),
      cardTheme: CardThemeData(
        color: raised,
        elevation: 2,
        shadowColor: ink.withValues(alpha: 0.10),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(AppSpacing.minTapTarget, buttonHeight),
          backgroundColor: signal,
          foregroundColor: onSignal,
          textStyle: textTheme.labelLarge,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.cta),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(AppSpacing.minTapTarget, buttonHeight),
          foregroundColor: ink,
          side: BorderSide(color: interactiveRule, width: stroke),
          textStyle: textTheme.labelLarge,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.cta),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize:
              const Size(AppSpacing.minTapTarget, AppSpacing.minTapTarget),
          foregroundColor: textButtonColor,
          textStyle: textTheme.labelLarge,
          shape: const StadiumBorder(),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize:
              const Size(AppSpacing.minTapTarget, AppSpacing.minTapTarget),
          foregroundColor: ink,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: raised,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: interactiveRule, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: interactiveRule, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          // 03 §3 focus ring: 2 px in the ink (15.82 on canvas light).
          borderSide: BorderSide(color: ink, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: error, width: 2),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: ink3),
        labelStyle: textTheme.bodyMedium?.copyWith(color: ink2),
        floatingLabelStyle: textTheme.labelMedium?.copyWith(color: ink2),
        prefixIconColor: ink2,
        suffixIconColor: ink2,
      ),
      // The month calendar of every date picker (trips, dive logs, gear): the
      // default dark picker reads muddy, so the header and the selected day
      // use the brand teal with an explicit on-colour.
      datePickerTheme: DatePickerThemeData(
        backgroundColor: raised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        headerBackgroundColor: deep,
        headerForegroundColor: onDeep,
        dayStyle: textTheme.bodyMedium,
        dayForegroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onDeep : ink,
        ),
        dayBackgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? deep : Colors.transparent,
        ),
        todayForegroundColor: WidgetStatePropertyAll(
          brightness == Brightness.dark ? AppColors.mint : deep,
        ),
        todayBorder: BorderSide(
          color: brightness == Brightness.dark ? AppColors.mint : deep,
        ),
        weekdayStyle: textTheme.labelSmall?.copyWith(
          color: ink2,
          fontWeight: FontWeight.w600,
        ),
        dividerColor: rule,
        dayOverlayColor: WidgetStatePropertyAll(
          deep.withValues(alpha: 0.14),
        ),
        yearForegroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onDeep : ink,
        ),
        yearBackgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? deep : Colors.transparent,
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: ground,
        indicatorColor: water,
        selectedIconTheme: IconThemeData(color: ink),
        unselectedIconTheme: IconThemeData(color: ink2),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(color: ink),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(color: ink2),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: signal,
        foregroundColor: onSignal,
        elevation: 4,
        focusElevation: 4,
        hoverElevation: 4,
        highlightElevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(19),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: rule,
        thickness: stroke,
        space: stroke,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: raised,
        selectedColor: signal,
        secondarySelectedColor: signal,
        checkmarkColor: onSignal,
        showCheckmark: false,
        side: BorderSide.none,
        elevation: 1,
        shadowColor: ink.withValues(alpha: 0.10),
        shape: const StadiumBorder(),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: ink2,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: textTheme.bodyMedium?.copyWith(
          color: onSignal,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        deleteIconColor: ink2,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: ground),
        actionTextColor: snackAction,
        elevation: 0,
        insetPadding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: raised,
        modalBackgroundColor: raised,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor: rule,
        dragHandleSize: const Size(38, 4),
        // A scrim tinted with the app's ink instead of pure black: the sheet
        // sits on the same water, it is not a hole cut in it.
        modalBarrierColor: brightness == Brightness.dark
            ? Colors.black.withValues(alpha: 0.55)
            : ink.withValues(alpha: 0.32),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: raised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(color: ink),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: ink2),
      ),
      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        iconColor: ink2,
        textColor: ink,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: controlColor,
        linearTrackColor: rule,
        circularTrackColor: rule,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: controlColor,
        inactiveTrackColor: rule,
        thumbColor: controlColor,
        overlayColor: water,
        trackHeight: 2,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        showValueIndicator: ShowValueIndicator.never,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? ground : ink3,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? controlColor : rule,
        ),
        trackOutlineColor: WidgetStatePropertyAll(rule),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? controlColor : null,
        ),
        checkColor: WidgetStatePropertyAll(ground),
        side: BorderSide(color: interactiveRule, width: stroke),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? controlColor : null,
        ),
        overlayColor: WidgetStatePropertyAll(water),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: ink,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        textStyle: textTheme.labelSmall?.copyWith(color: ground),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: controlColor,
        selectionColor: water,
        selectionHandleColor: controlColor,
      ),
      splashColor: ink.withValues(alpha: 0.08),
      highlightColor: ink.withValues(alpha: 0.05),
      disabledColor: ink3.withValues(alpha: 0.5),
      hintColor: ink3,
      unselectedWidgetColor: ink2,
      tabBarTheme: TabBarThemeData(indicatorColor: controlColor),
      secondaryHeaderColor: water,
    );
  }

  static ThemeData light() {
    return _build(
      brightness: Brightness.light,
      ground: AppColors.ground,
      raised: AppColors.raised,
      ink: AppColors.ink,
      ink2: AppColors.ink2,
      ink3: AppColors.ink3,
      rule: AppColors.rule,
      accent: AppColors.accent,
      onAccent: AppColors.ground,
      deep: AppColors.deep,
      onDeep: AppColors.onDeep,
      water: AppColors.water,
      contour: AppColors.contour,
      error: AppColors.error,
      signal: AppColors.signal,
      onSignal: AppColors.onSignal,
      sunlight: false,
    );
  }

  static ThemeData dark() {
    return _build(
      brightness: Brightness.dark,
      ground: AppColors.darkGround,
      raised: AppColors.darkRaised,
      ink: AppColors.darkInk,
      ink2: AppColors.darkInk2,
      ink3: AppColors.darkInk3,
      rule: AppColors.darkRule,
      accent: AppColors.data,
      onAccent: AppColors.darkGround,
      deep: const Color(0xFF146B7D),
      onDeep: AppColors.darkInk,
      water: AppColors.darkWater,
      contour: AppColors.darkContour,
      error: const Color(0xFFFFB4A2),
      signal: AppColors.darkSignal,
      onSignal: AppColors.darkOnSignal,
      sunlight: false,
    );
  }

  /// Sunlight high-contrast theme: brighter paper, thicker rules, 56 px
  /// actions. Same chart language, tuned for glare.
  static ThemeData sunlight() {
    return _build(
      brightness: Brightness.light,
      ground: const Color(0xFFFFFFFF),
      raised: const Color(0xFFF2F7F8),
      ink: const Color(0xFF04191F),
      ink2: const Color(0xFF2E4C53),
      ink3: const Color(0xFF527378),
      rule: const Color(0xFFAFCACD),
      accent: const Color(0xFF0A5F68),
      onAccent: const Color(0xFFFFFFFF),
      deep: const Color(0xFF0A5F68),
      onDeep: const Color(0xFFFFFFFF),
      water: const Color(0xFFDDEDEF),
      contour: const Color(0xFF7FA8AC),
      error: const Color(0xFFA3261B),
      signal: const Color(0xFFFF7A55),
      onSignal: const Color(0xFF10202A),
      sunlight: true,
    );
  }

  static ThemeData get lightTheme => light();
  static ThemeData get darkTheme => dark();
  static ThemeData get sunlightTheme => sunlight();
}
