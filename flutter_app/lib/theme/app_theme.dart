import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// 全局主题：纯正的 Apple 原生浅色 / 深色两套。
///
/// 设计原则：
/// - 单一主强调色 System Blue，其余语义色只在状态处出现；
/// - 底色用 System Grouped Background，卡片纯白 / #1C1C1E，靠留白与 0.5pt
///   分隔线分组，不用边框和阴影堆叠层次；
/// - 去掉 Material 水波纹，交互反馈交给按压缩放与触觉；
/// - 圆角统一走 ContinuousRectangleBorder（连续超椭圆）。
class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(_lightScheme(), isDark: false);

  static ThemeData dark() => _build(_darkScheme(), isDark: true);

  /// 供需要语义色的组件在主题外取色。
  static ColorScheme lightScheme() => _lightScheme();
  static ColorScheme darkScheme() => _darkScheme();

  // ---------------------------------------------------------------- 配色

  static ColorScheme _lightScheme() {
    final base = ColorScheme.fromSeed(
      seedColor: AppPalette.bayLight,
      brightness: Brightness.light,
    );
    return base.copyWith(
      // 海湾蓝：白天唯一主强调色
      primary: AppPalette.bayLight,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFDCF1FB),
      onPrimaryContainer: const Color(0xFF003A57),
      secondary: AppPalette.tealLight,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFE1F4FD),
      onSecondaryContainer: const Color(0xFF0B5C7A),
      tertiary: AppPalette.orangeLight,
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFFFEFD9),
      onTertiaryContainer: const Color(0xFF7A4A00),
      // 小字承载错误信息，用压暗一档的红保证 4.5:1
      error: AppPalette.redInkLight,
      onError: Colors.white,
      errorContainer: const Color(0xFFFFE8E6),
      onErrorContainer: const Color(0xFF8B000C),
      surface: AppPalette.cardLight,
      onSurface: AppPalette.labelLight,
      onSurfaceVariant: AppPalette.secondaryLabelLight,
      surfaceContainerLowest: AppPalette.cardLight,
      surfaceContainerLow: const Color(0xFFF7F5EC),
      surfaceContainer: AppPalette.creamCanvas,
      surfaceContainerHigh: AppPalette.fillLight,
      surfaceContainerHighest: const Color(0xFFDCD7C8),
      outline: AppPalette.separatorWarmLight,
      outlineVariant: AppPalette.separatorSoftWarmLight,
      surfaceTint: Colors.transparent,
      inverseSurface: const Color(0xFF1C1C1E),
      onInverseSurface: Colors.white,
      shadow: Colors.black,
      scrim: Colors.black,
    );
  }

  static ColorScheme _darkScheme() {
    final base = ColorScheme.fromSeed(
      seedColor: AppPalette.bayDark,
      brightness: Brightness.dark,
    );
    return base.copyWith(
      // 亮海湾蓝：纯黑底上仍是同一个色相，不偏紫
      primary: AppPalette.bayDark,
      onPrimary: const Color(0xFF00263A),
      primaryContainer: const Color(0xFF0B3350),
      onPrimaryContainer: const Color(0xFFB6E3FA),
      secondary: AppPalette.tealDark,
      onSecondary: const Color(0xFF00344A),
      secondaryContainer: const Color(0xFF0F3B4C),
      onSecondaryContainer: const Color(0xFFC3ECFF),
      tertiary: AppPalette.orangeDark,
      onTertiary: const Color(0xFF3A1F00),
      tertiaryContainer: const Color(0xFF4A2E00),
      onTertiaryContainer: const Color(0xFFFFD9A0),
      error: AppPalette.redDark,
      onError: const Color(0xFF3A0002),
      errorContainer: const Color(0xFF4A0E0B),
      onErrorContainer: const Color(0xFFFFD5D2),
      surface: AppPalette.cardDark,
      onSurface: AppPalette.labelDark,
      onSurfaceVariant: AppPalette.secondaryLabelDark,
      surfaceContainerLowest: AppPalette.groupedDark,
      surfaceContainerLow: const Color(0xFF141416),
      surfaceContainer: AppPalette.cardDark,
      surfaceContainerHigh: AppPalette.fillDark,
      surfaceContainerHighest: const Color(0xFF3A3A3C),
      outline: const Color(0xFF545456),
      outlineVariant: AppPalette.separatorDark,
      surfaceTint: Colors.transparent,
      inverseSurface: Colors.white,
      onInverseSurface: const Color(0xFF1C1C1E),
      shadow: Colors.black,
      scrim: Colors.black,
    );
  }

  // ---------------------------------------------------------------- 组装

  static ThemeData _build(ColorScheme scheme, {required bool isDark}) {
    final text = _textTheme(scheme);
    final canvas = isDark ? AppPalette.groupedDark : AppPalette.groupedLight;
    final card = isDark ? AppPalette.cardDark : AppPalette.cardLight;
    final fill = isDark ? AppPalette.fillDark : AppPalette.fillLight;
    final field =
        isDark ? AppPalette.fillTertiaryDark : AppPalette.fillTertiaryLight;
    final separator =
        isDark ? AppPalette.separatorDark : AppPalette.separatorLight;

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      cardColor: card,
      dividerColor: separator,
      fontFamily: AppFont.sans,
      textTheme: text,
      primaryTextTheme: text,
      // 去水波纹：iOS 没有涟漪，按下反馈交给缩放 + 触觉
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: scheme.primary.withValues(alpha: 0.04),
      focusColor: scheme.primary.withValues(alpha: 0.08),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      iconTheme: IconThemeData(color: scheme.onSurface, size: 20),
      primaryIconTheme: IconThemeData(color: scheme.primary, size: 20),
      cupertinoOverrideTheme: _cupertino(scheme, canvas, card),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: cupertino.CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: cupertino.CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: cupertino.CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: cupertino.CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: cupertino.CupertinoPageTransitionsBuilder(),
        },
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.22),
        selectionHandleColor: scheme.primary,
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: canvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        toolbarHeight: 44,
        titleTextStyle: text.headlineSmall,
        iconTheme: IconThemeData(color: scheme.onSurface, size: 20),
        actionsIconTheme: IconThemeData(color: scheme.primary, size: 20),
      ),
      cardTheme: CardThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: AppRadius.cardShape,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.primary.withValues(alpha: 0.35),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.8),
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          elevation: 0,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
          shape: AppRadius.buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor:
              isDark ? AppPalette.blueInkDark : AppPalette.blueInkLight,
          backgroundColor: isDark
              ? scheme.primary.withValues(alpha: 0.12)
              : scheme.primary.withValues(alpha: 0.08),
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
          side: BorderSide.none,
          shape: AppRadius.buttonShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor:
              isDark ? AppPalette.blueInkDark : AppPalette.blueInkLight,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w400),
          shape: AppRadius.continuous(AppRadius.sm),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size(44, 44),
          iconSize: 20,
          shape: const CircleBorder(),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: field,
        isDense: false,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: text.bodyMedium?.copyWith(
          color: isDark
              ? AppPalette.tertiaryLabelDark
              : AppPalette.tertiaryLabelLight,
        ),
        labelStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        floatingLabelStyle: AppText.footnote.copyWith(color: scheme.primary),
        helperStyle: AppText.footnote.copyWith(color: scheme.onSurfaceVariant),
        errorStyle: AppText.footnote.copyWith(color: scheme.error),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: _fieldBorder(BorderSide.none),
        enabledBorder: _fieldBorder(BorderSide.none),
        focusedBorder: _fieldBorder(
          BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: _fieldBorder(BorderSide(color: scheme.error, width: 1)),
        focusedErrorBorder: _fieldBorder(
          BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : (isDark ? const Color(0xFF39393D) : AppPalette.fillLight),
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      dividerTheme: DividerThemeData(
        color: separator,
        thickness: AppGap.hairline,
        space: AppGap.hairline,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isDark ? const Color(0xFF2C2C2E) : const Color(0xFF1C1C1E),
        contentTextStyle: AppText.subhead.copyWith(color: Colors.white),
        actionTextColor: AppPalette.blueInkDark,
        elevation: 0,
        shape: AppRadius.continuous(AppRadius.md),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: card,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor:
            isDark ? const Color(0xFF48484A) : const Color(0xFFC7C7CC),
        dragHandleSize: const Size(36, 5),
        shape: AppRadius.sheetShape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? const Color(0xFF2C2C2E) : card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: AppRadius.continuous(AppRadius.xl),
        titleTextStyle: text.headlineSmall,
        contentTextStyle:
            AppText.subhead.copyWith(color: scheme.onSurfaceVariant),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? AppPalette.fillDark : AppPalette.fillLight,
        selectedColor: scheme.primary.withValues(alpha: 0.16),
        side: BorderSide.none,
        labelStyle: AppText.footnote.copyWith(color: scheme.onSurface),
        secondaryLabelStyle: AppText.footnote.copyWith(color: scheme.primary),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: const StadiumBorder(),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        minVerticalPadding: 10,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppGap.page),
        shape: AppRadius.continuous(AppRadius.sm),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: fill,
        circularTrackColor: fill,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: fill,
        thumbColor: Colors.white,
        trackHeight: 4,
        overlayShape: SliderComponentShape.noOverlay,
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 12,
          elevation: 3,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: ShapeDecoration(
          color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFF1C1C1E),
          shape: AppRadius.continuous(AppRadius.sm),
        ),
        textStyle: AppText.caption1.copyWith(color: Colors.white),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isDark ? const Color(0xFF2C2C2E) : card,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: AppRadius.continuous(AppRadius.md),
        textStyle: text.bodyMedium,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        elevation: 0,
        height: 56,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return AppText.caption2.copyWith(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
    );
  }

  static OutlineInputBorder _fieldBorder(BorderSide side) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: side,
    );
  }

  // ---------------------------------------------------------------- Cupertino

  /// 让 CupertinoSwitch / CupertinoActivityIndicator / Cupertino 弹窗
  /// 也拿到同一套品牌色与字体。
  static cupertino.NoDefaultCupertinoThemeData _cupertino(
    ColorScheme scheme,
    Color canvas,
    Color card,
  ) {
    final onSurface = scheme.onSurface;
    return cupertino.NoDefaultCupertinoThemeData(
      brightness: scheme.brightness,
      primaryColor: scheme.primary,
      primaryContrastingColor: scheme.onPrimary,
      scaffoldBackgroundColor: canvas,
      // 导航栏静止态与页面分组底色同色，避免出现白/灰断层
      barBackgroundColor: canvas,
      textTheme: cupertino.CupertinoTextThemeData(
        primaryColor: scheme.primary,
        textStyle: TextStyle(
          fontFamily: AppFont.sans,
          fontSize: 17,
          height: 1.41,
          letterSpacing: -0.41,
          color: onSurface,
        ),
        actionTextStyle: TextStyle(
          fontFamily: AppFont.sans,
          fontSize: 17,
          color: scheme.primary,
        ),
        navTitleTextStyle: TextStyle(
          fontFamily: AppFont.sans,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
        navLargeTitleTextStyle: TextStyle(
          fontFamily: AppFont.sans,
          fontSize: 34,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.37,
          color: onSurface,
        ),
        tabLabelTextStyle: TextStyle(
          fontFamily: AppFont.sans,
          fontSize: 10,
          fontWeight: FontWeight.w500,
          color: onSurface,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 字阶

  static TextTheme _textTheme(ColorScheme scheme) {
    TextStyle s(
      double size,
      FontWeight weight,
      double height, {
      double tracking = 0,
      List<FontFeature>? features,
    }) {
      return TextStyle(
        fontFamily: AppFont.sans,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: tracking,
        fontFeatures: features,
      );
    }

    final theme = TextTheme(
      // Large Title 34 / Title1 28 / Title2 22
      displayLarge: s(34, FontWeight.w700, 1.2,
          tracking: 0.37, features: AppText.tabular),
      displayMedium: s(28, FontWeight.w700, 1.21,
          tracking: 0.36, features: AppText.tabular),
      displaySmall: s(22, FontWeight.w700, 1.27,
          tracking: 0.35, features: AppText.tabular),
      // Title3 20 / Headline 17
      headlineLarge: s(22, FontWeight.w700, 1.27, tracking: 0.35),
      headlineMedium: s(20, FontWeight.w600, 1.25, tracking: -0.45),
      headlineSmall: s(17, FontWeight.w600, 1.29, tracking: -0.41),
      titleLarge: s(17, FontWeight.w600, 1.29, tracking: -0.41),
      titleMedium: s(16, FontWeight.w600, 1.31, tracking: -0.32),
      titleSmall: s(15, FontWeight.w600, 1.33, tracking: -0.24),
      // Body 17 / Callout 16 / Subhead 15 / Footnote 13
      bodyLarge: s(17, FontWeight.w400, 1.41, tracking: -0.41),
      bodyMedium: s(16, FontWeight.w400, 1.31, tracking: -0.32),
      bodySmall: s(13, FontWeight.w400, 1.38, tracking: -0.08),
      // 按钮与标注
      labelLarge: s(17, FontWeight.w600, 1.29, tracking: -0.41),
      labelMedium: s(15, FontWeight.w500, 1.33, tracking: -0.24),
      labelSmall: s(12, FontWeight.w400, 1.33),
    );

    return theme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
  }
}
