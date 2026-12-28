import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';

/// Lanka Radar's look: a calm page of white (or near black) with one teal, and
/// orange only for what costs you: a price going up, a date closing, a power
/// cut. Text comes in three strengths: [ColorScheme.onSurface],
/// [ColorScheme.onSurfaceVariant] and, for marks and decimals only,
/// [ColorScheme.outline].
///
/// Cards sit on [ColorScheme.surfaceContainerLowest], a step off the page;
/// what is chosen, and the circles behind icons, on
/// [ColorScheme.surfaceContainerHigh]. Tamil text falls back to the phone's own
/// Tamil font.
abstract final class AppTheme {
  static const fontFamily = 'Albert Sans';

  static final ThemeData light = _build(_lightColors);
  static final ThemeData dark = _build(_darkColors);

  static const _teal = Color(0xFF0B7767);

  static final _lightColors = ColorScheme.fromSeed(seedColor: _teal).copyWith(
    primary: _teal,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFD5EFEA),
    onPrimaryContainer: const Color(0xFF00322B),
    secondaryContainer: const Color(0xFFE8EFED),
    onSecondaryContainer: const Color(0xFF0C1614),
    tertiary: const Color(0xFFA5560B),
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFFFBE9D6),
    onTertiaryContainer: const Color(0xFF4A2500),
    surface: Colors.white,
    onSurface: const Color(0xFF0C1614),
    onSurfaceVariant: const Color(0xFF5C6E69),
    surfaceContainerLowest: const Color(0xFFF3F7F6),
    surfaceContainerLow: const Color(0xFFF3F7F6),
    surfaceContainer: const Color(0xFFF0F5F4),
    surfaceContainerHigh: const Color(0xFFE8EFED),
    surfaceContainerHighest: const Color(0xFFE8EFED),
    outline: const Color(0xFF7C8D88),
    outlineVariant: const Color(0xFFE9EFED),
  );

  static final _darkColors =
      ColorScheme.fromSeed(
        seedColor: _teal,
        brightness: Brightness.dark,
      ).copyWith(
        primary: const Color(0xFF6FE0CB),
        onPrimary: const Color(0xFF00382F),
        primaryContainer: const Color(0xFF12403A),
        onPrimaryContainer: const Color(0xFFC6EEE8),
        secondaryContainer: const Color(0xFF1B2725),
        onSecondaryContainer: const Color(0xFFEEF4F2),
        tertiary: const Color(0xFFF5A65F),
        onTertiary: const Color(0xFF452B00),
        tertiaryContainer: const Color(0xFF43290F),
        onTertiaryContainer: const Color(0xFFFFDFBF),
        surface: const Color(0xFF0A1110),
        onSurface: const Color(0xFFEEF4F2),
        onSurfaceVariant: const Color(0xFF93A5A0),
        surfaceContainerLowest: const Color(0xFF121B1A),
        surfaceContainerLow: const Color(0xFF121B1A),
        surfaceContainer: const Color(0xFF151F1D),
        surfaceContainerHigh: const Color(0xFF1B2725),
        surfaceContainerHighest: const Color(0xFF1B2725),
        outline: const Color(0xFF5F716C),
        outlineVariant: const Color(0xFF1A2523),
      );

  static ThemeData _build(ColorScheme colors) {
    final base = ThemeData(colorScheme: colors, fontFamily: fontFamily);
    final text = _tuneText(base.textTheme);
    final card = colors.surfaceContainerLowest;
    final menu = colors.brightness == Brightness.dark
        ? colors.surfaceContainerHigh
        : colors.surface;
    const pill = StadiumBorder();

    return base.copyWith(
      extensions: [
        if (colors.brightness == Brightness.dark) Marks.dark else Marks.light,
      ],
      textTheme: text,
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge,
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (context) => const Icon(AppIcons.back),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 66,
        backgroundColor: colors.surface,
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 25,
            color: states.contains(WidgetState.selected)
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? colors.onSurface
                : colors.onSurfaceVariant,
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: menu,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 12),
        minVerticalPadding: 12,
        iconColor: colors.onSurfaceVariant,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: pill,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: pill,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: pill, textStyle: text.labelLarge),
      ),
      chipTheme: ChipThemeData(
        shape: pill,
        side: BorderSide(color: colors.outlineVariant),
        backgroundColor: card,
        labelStyle: text.labelLarge?.copyWith(color: colors.onSurface),
      ),
      searchBarTheme: SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll(card),
        elevation: const WidgetStatePropertyAll(2),
        textStyle: WidgetStatePropertyAll(text.bodyLarge),
        hintStyle: WidgetStatePropertyAll(
          text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: menu,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(color: colors.outlineVariant),
      // Android's predictive back: the page follows your back gesture.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        },
      ),
    );
  }

  /// One family, with the weight doing the work: semibold titles over
  /// regular body text, and tighter tracking as the size grows.
  static TextTheme _tuneText(TextTheme base) {
    TextStyle? tune(
      TextStyle? style,
      double size,
      double lineHeight,
      FontWeight weight,
      double tracking,
    ) => style?.copyWith(
      fontSize: size,
      height: lineHeight / size,
      fontWeight: weight,
      letterSpacing: tracking,
    );

    return base.copyWith(
      displaySmall: tune(base.displaySmall, 34, 40, FontWeight.w600, -0.6),
      headlineSmall: tune(base.headlineSmall, 26, 32, FontWeight.w600, -0.3),
      titleLarge: tune(base.titleLarge, 23, 28, FontWeight.w600, -0.35),
      titleMedium: tune(base.titleMedium, 16, 22, FontWeight.w600, 0),
      titleSmall: tune(base.titleSmall, 14, 20, FontWeight.w600, 0.1),
      bodyLarge: tune(base.bodyLarge, 16, 24, FontWeight.w400, 0.1),
      bodyMedium: tune(base.bodyMedium, 14, 20, FontWeight.w400, 0.1),
      bodySmall: tune(base.bodySmall, 12, 16, FontWeight.w400, 0.2),
      labelLarge: tune(base.labelLarge, 15, 20, FontWeight.w600, 0.1),
      labelMedium: tune(base.labelMedium, 12, 16, FontWeight.w600, 0.2),
    );
  }
}

/// Numbers that line up in columns and roll in place.
const tabular = [FontFeature.tabularFigures()];

/// The text of the redesigned screens, in the four sizes they are made of.
abstract final class AppText {
  /// The name of a group of rows.
  static TextStyle heading(BuildContext context) =>
      _text(context, 15.5, FontWeight.w600);

  /// What a row is about.
  static TextStyle row(BuildContext context) =>
      _text(context, 16, FontWeight.w500);

  /// What a row adds in a few words, quieter.
  static TextStyle detail(BuildContext context) => _text(
    context,
    13,
    FontWeight.w400,
  ).copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

  /// A row's number.
  static TextStyle value(BuildContext context) =>
      _text(context, 16.5, FontWeight.w600).copyWith(fontFeatures: tabular);

  /// The number a screen is about.
  static TextStyle hero(BuildContext context) => _text(
    context,
    56,
    FontWeight.w600,
  ).copyWith(height: 62 / 56, letterSpacing: -1.96, fontFeatures: tabular);

  static TextStyle _text(
    BuildContext context,
    double size,
    FontWeight weight,
  ) => Theme.of(context).textTheme.bodyMedium!.copyWith(
    fontSize: size,
    height: 1.25,
    fontWeight: weight,
    letterSpacing: 0,
  );
}

/// A number large: the hero of a screen (44) or of a tile (30).
TextStyle bigNumber(BuildContext context, {double size = 30}) =>
    Theme.of(context).textTheme.displaySmall!.copyWith(
      fontSize: size,
      height: 1.1,
      fontWeight: FontWeight.w500,
      letterSpacing: -size / 40,
      fontFeatures: tabular,
    );

/// The colours that mark days and points: a holiday, an exam and a closing
/// date. Stepped apart from the brand's teal and orange so that each pair stays
/// apart for colour-blind eyes, in both modes.
@immutable
class Marks extends ThemeExtension<Marks> {
  const Marks({
    required this.holiday,
    required this.exam,
    required this.closing,
  });

  static const light = Marks(
    holiday: Color(0xFF008C7E),
    exam: Color(0xFF6250D6),
    closing: Color(0xFFA65E00),
  );

  static const dark = Marks(
    holiday: Color(0xFF26A898),
    exam: Color(0xFF9085E9),
    closing: Color(0xFFC47F1F),
  );

  final Color holiday;
  final Color exam;
  final Color closing;

  static Marks of(BuildContext context) =>
      Theme.of(context).extension<Marks>() ?? light;

  @override
  Marks copyWith({Color? holiday, Color? exam, Color? closing}) => Marks(
    holiday: holiday ?? this.holiday,
    exam: exam ?? this.exam,
    closing: closing ?? this.closing,
  );

  @override
  Marks lerp(Marks? other, double t) => other == null
      ? this
      : Marks(
          holiday: Color.lerp(holiday, other.holiday, t)!,
          exam: Color.lerp(exam, other.exam, t)!,
          closing: Color.lerp(closing, other.closing, t)!,
        );
}
