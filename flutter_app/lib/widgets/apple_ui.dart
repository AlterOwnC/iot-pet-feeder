import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// 苹果级基础组件库。
///
/// 这一层只放「跨页面复用、且必须严格符合 HIG」的原子组件：
/// 按压反馈、分组容器、悬浮玻璃层、分区标题。
/// 具体业务组件（卡片、指标、计划行…）在 widgets/ 下基于这些原子组合。

// ---------------------------------------------------------------- 按压反馈

/// 按下缩放 0.97 + 弹簧回弹 + 轻触觉，替代 Material 水波纹。
///
/// - 系统开启「减弱动态效果」时不缩放，只保留触觉；
/// - 默认保证 44×44pt 最小热区（HIG Accessibility）。
class ApplePressable extends StatefulWidget {
  const ApplePressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.97,
    this.haptic = true,
    this.enforceMinTarget = true,
    this.enabled = true,
    this.semanticsLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// 按下时缩到多小，默认 0.97（再小就有廉价感）
  final double scale;

  /// 是否触发 HapticFeedback.lightImpact()
  final bool haptic;

  /// 是否强制 44×44 最小触控热区
  final bool enforceMinTarget;

  final bool enabled;

  /// 图标型控件必须给读屏文案
  final String? semanticsLabel;

  @override
  State<ApplePressable> createState() => _ApplePressableState();
}

class _ApplePressableState extends State<ApplePressable> {
  bool _pressed = false;

  bool get _interactive =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  void _setPressed(bool value) {
    if (!_interactive || _pressed == value) return;
    setState(() => _pressed = value);
  }

  void _handleTap() {
    if (!widget.enabled) return;
    if (widget.haptic) {
      services.HapticFeedback.lightImpact();
    }
    widget.onTap?.call();
  }

  void _handleLongPress() {
    if (!widget.enabled) return;
    if (widget.haptic) {
      services.HapticFeedback.mediumImpact();
    }
    widget.onLongPress?.call();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.reduced(context);

    Widget content = widget.child;
    if (widget.enforceMinTarget) {
      content = ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: AppGap.touchTarget,
          minHeight: AppGap.touchTarget,
        ),
        child: content,
      );
    }

    content = AnimatedScale(
      scale: _pressed && !reduce ? widget.scale : 1,
      duration: reduce ? Duration.zero : AppMotion.fast,
      curve: AppMotion.spring,
      alignment: Alignment.center,
      child: content,
    );

    if (!_interactive) {
      return Semantics(
        label: widget.semanticsLabel,
        enabled: widget.enabled,
        child: content,
      );
    }

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap == null ? null : _handleTap,
        onLongPress: widget.onLongPress == null ? null : _handleLongPress,
        child: content,
      ),
    );
  }
}

// ---------------------------------------------------------------- 分组容器

/// iOS InsetGrouped 分组容器。
///
/// 白色（深色 #1C1C1E）连续圆角卡片 + 内部自动插入带左缩进的 0.5pt 细分割线，
/// 可选顶部小标题与底部说明文字。页面里所有「成组的信息」都应该装在这里，
/// 而不是一张张独立的浮起卡片。
class AppleGroupedSection extends StatelessWidget {
  const AppleGroupedSection({
    super.key,
    required this.children,
    this.header,
    this.footer,
    this.margin = const EdgeInsets.symmetric(horizontal: AppGap.page),
    this.dividerInset = AppGap.page,
    this.color,
    this.radius = AppRadius.cardRadius,
    this.separatorColor,
    this.headerPadding =
        const EdgeInsets.fromLTRB(AppGap.page + 2, 0, AppGap.page, 7),
    this.footerPadding =
        const EdgeInsets.fromLTRB(AppGap.page + 2, 7, AppGap.page, 0),
  });

  final List<Widget> children;

  /// 顶部小标题，例如「设备与接入」
  final String? header;

  /// 底部说明，用来解释这一组为什么存在
  final String? footer;

  final EdgeInsetsGeometry margin;

  /// 分割线左缩进，对齐标题文字而不是图标
  final double dividerInset;

  final Color? color;
  final double radius;
  final Color? separatorColor;
  final EdgeInsetsGeometry headerPadding;
  final EdgeInsetsGeometry footerPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final separator = separatorColor ?? scheme.outlineVariant;

    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i != children.length - 1) {
        rows.add(
          Padding(
            padding: EdgeInsets.only(left: dividerInset),
            child: SizedBox(
              height: AppGap.hairline,
              child: ColoredBox(color: separator),
            ),
          ),
        );
      }
    }

    final caption = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Padding(
              padding: headerPadding,
              child: Semantics(
                header: true,
                child: Text(header!, style: caption),
              ),
            ),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: color ?? scheme.surface,
              shape: AppRadius.continuous(radius),
            ),
            child: Column(children: rows),
          ),
          if (footer != null)
            Padding(
              padding: footerPadding,
              child: Text(footer!, style: caption),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 液态玻璃

/// iOS 26 Liquid Glass 悬浮功能层。
///
/// **只允许用于悬浮导航栏 / 悬浮控制栏**（浮动在内容之上的功能层），
/// 普通内容卡片一律用 [AppleGroupedSection] 或纯色卡片，绝不上玻璃。
///
/// 组成：BackdropFilter 背景模糊 + 半透明填充 + 1px 高光描边；
/// 系统开启「增强对比度」时降级为不透明表面（Flutter 拿不到
/// Reduce Transparency 信号，用 highContrast 作为回退线索）。
class AppleLiquidGlass extends StatelessWidget {
  const AppleLiquidGlass({
    super.key,
    required this.child,
    this.blur = 24,
    this.fillOpacity = 0.72,
    this.radius = AppRadius.pill,
    this.padding,
    this.margin,
    this.elevated = true,
  });

  final Widget child;

  /// 模糊半径：常规 20–40，clear 变体 8–16
  final double blur;

  /// 填充不透明度：常规 0.6–0.8
  final double fillOpacity;

  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  /// 是否投一层极淡的中性阴影，把悬浮层与内容分开
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.of(context).highContrast;

    final highlightColor = highContrast
        ? scheme.outline
        : (isDark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.72));

    final fill = highContrast
        ? scheme.surface
        : (isDark
            ? AppPalette.cardDark.withValues(alpha: fillOpacity)
            : Colors.white.withValues(alpha: fillOpacity));

    final shape = AppRadius.continuous(
      radius,
      side: BorderSide(width: 1, color: highlightColor),
    );

    Widget surface = DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: shape),
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );

    if (!highContrast) {
      surface = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: surface,
        ),
      );
    }

    // 阴影必须画在裁剪层之外，否则会被 ClipRRect 一起裁掉。
    if (elevated) {
      surface = DecoratedBox(
        decoration: ShapeDecoration(
          shape: AppRadius.continuous(radius),
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.10),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: surface,
      );
    }

    return margin == null ? surface : Padding(padding: margin!, child: surface);
  }
}

// ---------------------------------------------------------------- 分区标题

/// 苹果风格分区标题：左侧标题（可选副标题），右侧一个文字动作。
class AppleSectionHeader extends StatelessWidget {
  const AppleSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.padding = const EdgeInsets.only(bottom: AppGap.sm),
  });

  final String title;
  final String? subtitle;
  final Widget? action;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.headlineMedium),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: AppGap.sm),
            action!,
          ],
        ],
      ),
    );
  }
}

/// 一行「文字动作」，用于分区标题右侧的「全部 / 编辑」。
class AppleTextAction extends StatelessWidget {
  const AppleTextAction({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return ApplePressable(
      onTap: onTap,
      haptic: false,
      semanticsLabel: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppText.subhead.copyWith(
                color: AppleColors.blueInk(context),
                fontWeight: FontWeight.w600,
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 2),
              Icon(icon, size: 14, color: AppleColors.blueInk(context)),
            ] else if (onTap != null)
              Icon(
                cupertino.CupertinoIcons.chevron_forward,
                size: 13,
                color: AppleColors.blueInk(context),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- 语义色取用

/// 语义状态色：同一语义在深浅两套外观下取不同值。
///
/// `*Ink` 变体用于承载小字（≥4.5:1），基础色用于圆点、图标与填充。
class AppleColors {
  AppleColors._();

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color blue(BuildContext context) =>
      isDark(context) ? AppPalette.blueDark : AppPalette.blueLight;

  /// 承载小字的蓝（≥4.5:1）
  static Color blueInk(BuildContext context) =>
      isDark(context) ? AppPalette.blueInkDark : AppPalette.blueInkLight;

  static Color green(BuildContext context) =>
      isDark(context) ? AppPalette.greenDark : AppPalette.greenLight;

  static Color greenInk(BuildContext context) =>
      isDark(context) ? AppPalette.greenInkDark : AppPalette.greenInkLight;

  static Color orange(BuildContext context) =>
      isDark(context) ? AppPalette.orangeDark : AppPalette.orangeLight;

  static Color orangeInk(BuildContext context) =>
      isDark(context) ? AppPalette.orangeInkDark : AppPalette.orangeInkLight;

  static Color red(BuildContext context) =>
      isDark(context) ? AppPalette.redDark : AppPalette.redLight;

  static Color redInk(BuildContext context) =>
      isDark(context) ? AppPalette.redInkDark : AppPalette.redInkLight;

  static Color teal(BuildContext context) =>
      isDark(context) ? AppPalette.tealDark : AppPalette.tealLight;

  static Color indigo(BuildContext context) =>
      isDark(context) ? AppPalette.indigoDark : AppPalette.indigoLight;

  static Color purple(BuildContext context) =>
      isDark(context) ? AppPalette.purpleDark : AppPalette.purpleLight;

  static Color pink(BuildContext context) =>
      isDark(context) ? AppPalette.pinkDark : AppPalette.pinkLight;

  /// 奶油黄点缀底：浅色是实色奶油，深色压成深琥珀。
  ///
  /// 只用于头像底、环后暖光、提示浅底这类"一小块温度"，
  /// 不要拿它铺卡片或整屏。
  static Color cream(BuildContext context) =>
      isDark(context) ? AppPalette.creamAccentDark : AppPalette.creamAccent;

  /// 奶油底上的前景色（浅色 6.9:1 / 深色 11.9:1）
  static Color creamInk(BuildContext context) =>
      isDark(context) ? AppPalette.creamAccent : AppPalette.creamInkLight;
}
