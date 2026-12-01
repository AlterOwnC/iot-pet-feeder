import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// 全局主题：一套暖橙浅色 + 一套暖调深色。
///
/// 所有组件都从这里取色与取字，页面里不再出现硬编码颜色，
/// 保证深浅两套主题切换时不会漏改。
class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final scheme = _lightScheme();
    return _build(scheme, AppPalette.cream, isDark: false);
  }

  static ThemeData dark() {
    final scheme = _darkScheme();
    return _build(scheme, AppPalette.nightCanvas, isDark: true);
  }

  // ---------------------------------------------------------------- 配色

  static ColorScheme _lightScheme() {
    final base = ColorScheme.fromSeed(
      seedColor: AppPalette.ember500,
      brightness: Brightness.light,
    );
    return base.copyWith(
      primary: AppPalette.ember600,
      onPrimary: Colors.white,
      primaryContainer: AppPalette.ember100,
      onPrimaryContainer: AppPalette.ember900,
      secondary: AppPalette.sage600,
      onSecondary: Colors.white,
      secondaryContainer: AppPalette.sage100,
      onSecondaryContainer: AppPalette.sage700,
      tertiary: AppPalette.honey500,
      onTertiary: Colors.white,
      tertiaryContainer: AppPalette.honey100,
      onTertiaryContainer: const Color(0xFF6B4A0F),
      error: AppPalette.danger,
      onError: Colors.white,
      errorContainer: AppPalette.dangerBg,
      onErrorContainer: const Color(0xFF5E1A0C),
      surface: AppPalette.paper,
      onSurface: AppPalette.ink,
      onSurfaceVariant: AppPalette.inkMuted,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: AppPalette.cream,
      surfaceContainer: AppPalette.creamDeep,
      surfaceContainerHigh: const Color(0xFFF2E7DA),
      surfaceContainerHighest: const Color(0xFFEDDFCF),
      outline: const Color(0xFFDDCDBB),
      outlineVariant: AppPalette.hairline,
      surfaceTint: Colors.transparent,
    );
  }

  static ColorScheme _darkScheme() {
    final base = ColorScheme.fromSeed(
      seedColor: AppPalette.ember500,
      brightness: Brightness.dark,
    );
    return base.copyWith(
      primary: AppPalette.nightEmber,
      onPrimary: const Color(0xFF3A1B0A),
      primaryContainer: const Color(0xFF4A2A18),
      onPrimaryContainer: const Color(0xFFFFD9C2),
      secondary: AppPalette.nightSage,
      onSecondary: const Color(0xFF10291A),
      secondaryContainer: const Color(0xFF2B3D31),
      onSecondaryContainer: const Color(0xFFD3E9D9),
      tertiary: const Color(0xFFE8BE72),
      onTertiary: const Color(0xFF3A2A08),
      tertiaryContainer: const Color(0xFF4A3818),
      onTertiaryContainer: const Color(0xFFF7E0B4),
      error: const Color(0xFFE79C87),
      onError: const Color(0xFF42130A),
      errorContainer: const Color(0xFF4E1F14),
      onErrorContainer: const Color(0xFFFBD5CA),
      surface: AppPalette.nightCard,
      onSurface: AppPalette.nightInk,
      onSurfaceVariant: AppPalette.nightInkMuted,
      surfaceContainerLowest: AppPalette.nightCanvas,
      surfaceContainerLow: AppPalette.nightSurface,
      surfaceContainer: AppPalette.nightCard,
      surfaceContainerHigh: AppPalette.nightCardHigh,
      surfaceContainerHighest: const Color(0xFF362B23),
      outline: AppPalette.nightHairline,
      outlineVariant: const Color(0xFF302620),
      surfaceTint: Colors.transparent,
    );
  }

  // ---------------------------------------------------------------- 组装

  static ThemeData _build(
    ColorScheme scheme,
    Color canvas, {
    required bool isDark,
  }) {
    final text = _textTheme(scheme);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      fontFamily: AppFont.sans,
      textTheme: text,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarThemeData(
        backgroundColor: canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        iconTheme: IconThemeData(color: scheme.onSurface, size: 22),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.card,
          side: BorderSide(color: scheme.outlineVariant, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
          shape: const StadiumBorder(),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          textStyle: text.labelLarge,
          side: BorderSide(color: scheme.outline),
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: scheme.onSurfaceVariant,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: isDark
            ? scheme.surfaceContainerHigh
            : AppPalette.creamDeep.withValues(alpha: 0.55),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        labelStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        floatingLabelStyle: text.bodySmall?.copyWith(color: scheme.primary),
        helperStyle: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        errorStyle: text.bodySmall?.copyWith(color: scheme.error),
        border: _inputBorder(scheme.outlineVariant),
        enabledBorder: _inputBorder(scheme.outlineVariant),
        focusedBorder: _inputBorder(scheme.primary, width: 1.6),
        errorBorder: _inputBorder(scheme.error),
        focusedErrorBorder: _inputBorder(scheme.error, width: 1.6),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return isDark ? AppPalette.nightInkMuted : Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return isDark
              ? AppPalette.nightCardHigh
              : AppPalette.creamDeep;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return scheme.outline;
        }),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? AppPalette.nightCardHigh : AppPalette.ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
        ),
        insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: text.bodySmall,
        shape: const StadiumBorder(),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppGap.lg),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHigh,
        circularTrackColor: scheme.surfaceContainerHigh,
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  // ---------------------------------------------------------------- 字阶

  static TextTheme _textTheme(ColorScheme scheme) {
    const tabular = [FontFeature.tabularFigures()];
    final base = Typography.material2021().black;

    TextStyle s(
      TextStyle? origin,
      double size,
      FontWeight weight,
      double height, {
      double tracking = 0,
      List<FontFeature>? features,
    }) {
      return (origin ?? const TextStyle()).copyWith(
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: tracking,
        fontFamily: AppFont.sans,
        fontFeatures: features,
      );
    }

    return base.copyWith(
      displayLarge: s(base.displayLarge, 46, FontWeight.w600, 1.05,
          tracking: -1.2, features: tabular),
      displayMedium: s(base.displayMedium, 36, FontWeight.w600, 1.08,
          tracking: -0.8, features: tabular),
      displaySmall: s(base.displaySmall, 30, FontWeight.w600, 1.1,
          tracking: -0.6, features: tabular),
      headlineLarge: s(base.headlineLarge, 26, FontWeight.w600, 1.2,
          tracking: -0.4),
      headlineMedium: s(base.headlineMedium, 22, FontWeight.w600, 1.25,
          tracking: -0.3),
      headlineSmall: s(base.headlineSmall, 20, FontWeight.w600, 1.3,
          tracking: -0.2),
      titleLarge: s(base.titleLarge, 17, FontWeight.w600, 1.35),
      titleMedium: s(base.titleMedium, 15, FontWeight.w600, 1.4),
      titleSmall: s(base.titleSmall, 13.5, FontWeight.w600, 1.4),
      bodyLarge: s(base.bodyLarge, 15, FontWeight.w400, 1.6),
      bodyMedium: s(base.bodyMedium, 14, FontWeight.w400, 1.6),
      bodySmall: s(base.bodySmall, 12.5, FontWeight.w400, 1.55),
      labelLarge: s(base.labelLarge, 14.5, FontWeight.w600, 1.3),
      labelMedium: s(base.labelMedium, 12.5, FontWeight.w500, 1.3),
      labelSmall: s(base.labelSmall, 11.5, FontWeight.w500, 1.3),
    ).apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
  }
}
