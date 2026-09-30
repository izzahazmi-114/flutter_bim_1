import 'package:flutter/material.dart';

/// "Friendly Communication" palette.
class BimColors {
  static const blue = Color(0xFF2563EB); // trust, communication — Recognize
  static const teal = Color(0xFF14B8A6); // learning, growth — Learn
  static const yellow = Color(0xFFFACC15); // energy, highlights — Dictionary
  static const lightBlue = Color(0xFFE0F2FE); // soft backgrounds, info cards
  static const offWhite = Color(0xFFF8FAFC); // main background
  static const navy = Color(0xFF0F172A); // main text

  static const darkBackground = Color(0xFF0B1220);
  static const darkSurface = Color(0xFF16213A);
}

/// Accent colours per app section, read with `FeatureColors.of(context)`.
@immutable
class FeatureColors extends ThemeExtension<FeatureColors> {
  const FeatureColors({
    required this.recognize,
    required this.recognizeSoft,
    required this.learn,
    required this.learnSoft,
    required this.dictionary,
    required this.dictionarySoft,
    required this.profileSoft,
  });

  final Color recognize;
  final Color recognizeSoft;
  final Color learn;
  final Color learnSoft;
  final Color dictionary;
  final Color dictionarySoft;
  final Color profileSoft;

  static FeatureColors of(BuildContext context) => Theme.of(context).extension<FeatureColors>()!;

  static const light = FeatureColors(
    recognize: BimColors.blue,
    recognizeSoft: BimColors.lightBlue,
    learn: BimColors.teal,
    learnSoft: Color(0xFFCCFBF1),
    dictionary: BimColors.yellow,
    dictionarySoft: Color(0xFFFEF9C3),
    profileSoft: BimColors.lightBlue,
  );

  static const dark = FeatureColors(
    recognize: Color(0xFF60A5FA),
    recognizeSoft: Color(0xFF1E3A8A),
    learn: Color(0xFF2DD4BF),
    learnSoft: Color(0xFF134E4A),
    dictionary: BimColors.yellow,
    dictionarySoft: Color(0xFF713F12),
    profileSoft: Color(0xFF1E293B),
  );

  @override
  FeatureColors copyWith() => this;

  @override
  FeatureColors lerp(FeatureColors? other, double t) => t < 0.5 || other == null ? this : other;
}

class AppTheme {
  static const radius = 20.0;

  static ThemeData light() => _build(
        Brightness.light,
        ColorScheme.fromSeed(seedColor: BimColors.blue).copyWith(
          primary: BimColors.blue,
          onPrimary: Colors.white,
          primaryContainer: BimColors.lightBlue,
          onPrimaryContainer: const Color(0xFF1E3A8A),
          secondary: BimColors.teal,
          onSecondary: Colors.white,
          tertiary: BimColors.yellow,
          onTertiary: BimColors.navy,
          surface: Colors.white,
          onSurface: BimColors.navy,
          onSurfaceVariant: const Color(0xFF475569),
          surfaceContainerHighest: const Color(0xFFF1F5F9),
          outline: const Color(0xFFCBD5E1),
          outlineVariant: const Color(0xFFE2E8F0),
        ),
        background: BimColors.offWhite,
        features: FeatureColors.light,
      );

  static ThemeData dark() => _build(
        Brightness.dark,
        ColorScheme.fromSeed(seedColor: BimColors.blue, brightness: Brightness.dark).copyWith(
          primary: const Color(0xFF60A5FA),
          onPrimary: BimColors.navy,
          primaryContainer: const Color(0xFF1E3A8A),
          onPrimaryContainer: BimColors.lightBlue,
          secondary: const Color(0xFF2DD4BF),
          onSecondary: BimColors.navy,
          tertiary: BimColors.yellow,
          onTertiary: BimColors.navy,
          surface: BimColors.darkSurface,
          onSurface: const Color(0xFFE2E8F0),
          onSurfaceVariant: const Color(0xFF94A3B8),
          surfaceContainerHighest: const Color(0xFF1E293B),
          outline: const Color(0xFF334155),
          outlineVariant: const Color(0xFF1E293B),
        ),
        background: BimColors.darkBackground,
        features: FeatureColors.dark,
      );

  static ThemeData _build(
    Brightness brightness,
    ColorScheme scheme, {
    required Color background,
    required FeatureColors features,
  }) {
    final isLight = brightness == Brightness.light;
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);
    // Font sizes are merged in here (not only later by MaterialApp), so the
    // component styles below get them too.
    final t = base.textTheme.merge(base.typography.englishLike);
    // Larger, bolder headings for readability.
    final text = t
        .copyWith(
          headlineSmall: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 17),
          bodyLarge: t.bodyLarge?.copyWith(fontSize: 17),
          bodyMedium: t.bodyMedium?.copyWith(fontSize: 15),
          labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
        )
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    final buttonShape = WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)));
    const buttonSize = WidgetStatePropertyAll(Size(64, 52));

    return base.copyWith(
      scaffoldBackgroundColor: background,
      textTheme: text,
      extensions: [features],
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: text.headlineSmall,
      ),
      // Soft shadow, no Material 3 tint.
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: isLight ? 2 : 0,
        shadowColor: BimColors.navy.withValues(alpha: 0.12),
        shape: shape,
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(shape: buttonShape, minimumSize: buttonSize, textStyle: WidgetStatePropertyAll(text.labelLarge)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(shape: buttonShape, minimumSize: buttonSize, textStyle: WidgetStatePropertyAll(text.labelLarge)),
      ),
      textButtonTheme: TextButtonThemeData(style: ButtonStyle(textStyle: WidgetStatePropertyAll(text.labelLarge))),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: buttonShape,
          minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: text.labelLarge,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: scheme.outline)),
        enabledBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: scheme.outline)),
      ),
      searchBarTheme: SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll(scheme.surface),
        elevation: const WidgetStatePropertyAll(1),
        shadowColor: WidgetStatePropertyAll(BimColors.navy.withValues(alpha: 0.12)),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
        constraints: const BoxConstraints(minHeight: 52),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        linearMinHeight: 8,
        linearTrackColor: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shadowColor: BimColors.navy.withValues(alpha: 0.2),
        labelTextStyle: WidgetStatePropertyAll(text.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: text.titleMedium,
      ),
      dialogTheme: DialogThemeData(shape: shape, surfaceTintColor: Colors.transparent),
      bottomSheetTheme: const BottomSheetThemeData(surfaceTintColor: Colors.transparent),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 24),
    );
  }
}
