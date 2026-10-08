import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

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

/// shadcn/ui-inspired Material theme (Zinc palette, Geist font, flat
/// bordered surfaces), matching the ShadApp theme set in main.dart so
/// Material and Shad* widgets look the same. Section accents stay in
/// [FeatureColors].
class AppTheme {
  static const radius = 10.0;
  static const _font = 'packages/shadcn_ui/Geist';

  /// The shadcn colour scheme for an app colour bought in the shop (see
  /// ShopItem), or the default Zinc.
  static ShadColorScheme shadScheme(String? colour, Brightness brightness) {
    final light = brightness == Brightness.light;
    return switch (colour) {
      'blue' => light ? const ShadBlueColorScheme.light() : const ShadBlueColorScheme.dark(),
      'rose' => light ? const ShadRoseColorScheme.light() : const ShadRoseColorScheme.dark(),
      'green' => light ? const ShadGreenColorScheme.light() : const ShadGreenColorScheme.dark(),
      'orange' => light ? const ShadOrangeColorScheme.light() : const ShadOrangeColorScheme.dark(),
      'violet' => light ? const ShadVioletColorScheme.light() : const ShadVioletColorScheme.dark(),
      _ => light ? const ShadZincColorScheme.light() : const ShadZincColorScheme.dark(),
    };
  }

  /// [colour]: an app colour from the shop, for buttons, switches and other
  /// highlights (null = the default black/white).
  static ThemeData light([String? colour]) => _build(
        Brightness.light,
        _accent(colour, Brightness.light, const ColorScheme.light(
          primary: Color(0xFF18181B), // zinc-900
          onPrimary: Color(0xFFFAFAFA),
          primaryContainer: Color(0xFFF4F4F5),
          onPrimaryContainer: Color(0xFF18181B),
          secondary: BimColors.teal,
          onSecondary: Colors.white,
          secondaryContainer: Color(0xFFF4F4F5),
          onSecondaryContainer: Color(0xFF18181B),
          tertiary: BimColors.yellow,
          onTertiary: BimColors.navy,
          error: Color(0xFFDC2626),
          surface: Colors.white,
          onSurface: Color(0xFF09090B),
          onSurfaceVariant: Color(0xFF71717A), // muted-foreground
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Color(0xFFFAFAFA),
          surfaceContainer: Color(0xFFF4F4F5),
          surfaceContainerHigh: Color(0xFFF4F4F5),
          surfaceContainerHighest: Color(0xFFF4F4F5), // muted
          outline: Color(0xFFE4E4E7), // border
          outlineVariant: Color(0xFFE4E4E7),
        )),
        background: Colors.white,
        features: FeatureColors.light,
      );

  static ThemeData dark([String? colour]) => _build(
        Brightness.dark,
        _accent(colour, Brightness.dark, const ColorScheme.dark(
          primary: Color(0xFFFAFAFA),
          onPrimary: Color(0xFF18181B),
          primaryContainer: Color(0xFF27272A),
          onPrimaryContainer: Color(0xFFFAFAFA),
          secondary: Color(0xFF2DD4BF),
          onSecondary: BimColors.navy,
          secondaryContainer: Color(0xFF27272A),
          onSecondaryContainer: Color(0xFFFAFAFA),
          tertiary: BimColors.yellow,
          onTertiary: BimColors.navy,
          error: Color(0xFFEF4444),
          surface: Color(0xFF09090B),
          onSurface: Color(0xFFFAFAFA),
          onSurfaceVariant: Color(0xFFA1A1AA),
          surfaceContainerLowest: Color(0xFF09090B),
          surfaceContainerLow: Color(0xFF18181B),
          surfaceContainer: Color(0xFF18181B),
          surfaceContainerHigh: Color(0xFF27272A),
          surfaceContainerHighest: Color(0xFF27272A),
          outline: Color(0xFF27272A),
          outlineVariant: Color(0xFF27272A),
        )),
        background: const Color(0xFF09090B),
        features: FeatureColors.dark,
      );

  static ColorScheme _accent(String? colour, Brightness brightness, ColorScheme scheme) {
    if (colour == null) return scheme;
    final shad = shadScheme(colour, brightness);
    return scheme.copyWith(primary: shad.primary, onPrimary: shad.primaryForeground);
  }

  static ThemeData _build(
    Brightness brightness,
    ColorScheme scheme, {
    required Color background,
    required FeatureColors features,
  }) {
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness, fontFamily: _font);
    // Font sizes are merged in here (not only later by MaterialApp), so the
    // component styles below get them too.
    final t = base.textTheme.merge(base.typography.englishLike.apply(fontFamily: _font));
    // shadcn type: semibold, slightly tight headings; readable body sizes.
    final text = t
        .copyWith(
          headlineSmall: t.headlineSmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.5),
          titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.4),
          titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 16),
          bodyLarge: t.bodyLarge?.copyWith(fontSize: 16),
          bodyMedium: t.bodyMedium?.copyWith(fontSize: 14, color: scheme.onSurfaceVariant),
          labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w500, fontSize: 14),
        )
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
    final border = BorderSide(color: scheme.outline);
    final r = BorderRadius.circular(radius);
    final r8 = BorderRadius.circular(8);
    final shape = RoundedRectangleBorder(borderRadius: r, side: border);
    const buttonSize = WidgetStatePropertyAll(Size(64, 44));
    final buttonShape = WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: r8));
    final input = OutlineInputBorder(borderRadius: r8, borderSide: border);

    return base.copyWith(
      scaffoldBackgroundColor: background,
      textTheme: text,
      extensions: [features],
      splashFactory: NoSplash.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        shape: Border(bottom: border),
      ),
      // Flat card with a 1px border, no shadow.
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: shape,
        margin: const EdgeInsets.symmetric(vertical: 4),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          shape: buttonShape,
          minimumSize: buttonSize,
          elevation: const WidgetStatePropertyAll(0),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          shape: buttonShape,
          minimumSize: buttonSize,
          elevation: const WidgetStatePropertyAll(0),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          shape: buttonShape,
          minimumSize: buttonSize,
          side: WidgetStatePropertyAll(border),
          foregroundColor: WidgetStatePropertyAll(scheme.onSurface),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(shape: buttonShape, textStyle: WidgetStatePropertyAll(text.labelLarge)),
      ),
      iconButtonTheme: IconButtonThemeData(style: ButtonStyle(shape: buttonShape)),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: buttonShape,
          side: WidgetStatePropertyAll(border),
          minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        side: border,
        backgroundColor: scheme.surface,
        selectedColor: scheme.primary,
        secondarySelectedColor: scheme.primary,
        checkmarkColor: scheme.onPrimary,
        labelStyle: text.labelLarge,
        secondaryLabelStyle: text.labelLarge?.copyWith(color: scheme.onPrimary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: input,
        enabledBorder: input,
        disabledBorder: input,
        focusedBorder: OutlineInputBorder(borderRadius: r8, borderSide: BorderSide(color: scheme.onSurface, width: 1.5)),
      ),
      searchBarTheme: SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll(scheme.surface),
        elevation: const WidgetStatePropertyAll(0),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        side: WidgetStatePropertyAll(border),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: r8)),
        constraints: const BoxConstraints(minHeight: 44),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearMinHeight: 6,
        linearTrackColor: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorShape: RoundedRectangleBorder(borderRadius: r8),
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall?.copyWith(fontWeight: FontWeight.w500)),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: r8),
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStatePropertyAll(scheme.surface),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.primary : scheme.outline,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      dialogTheme: DialogThemeData(shape: shape, backgroundColor: scheme.surface, surfaceTintColor: Colors.transparent),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: const BorderRadius.vertical(top: Radius.circular(16)), side: border),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: r8),
      ),
      dividerTheme: DividerThemeData(color: scheme.outline, space: 24, thickness: 1),
    );
  }
}
