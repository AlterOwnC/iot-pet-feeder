import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'apple_ui.dart';

/// 统一的卡片容器（iOS 分组卡片）。
///
/// 纯色表面 + 连续超椭圆圆角 + 0.5pt 发丝描边，不投暖色阴影、不叠边框。
/// 需要「一组多行」时优先用 [AppleGroupedSection]，卡片内部会自动分线。
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppGap.lg),
    this.color,
    this.onTap,
    this.radius = AppRadius.cardRadius,
    this.border = true,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final VoidCallback? onTap;
  final double radius;
  final bool border;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final decoration = ShapeDecoration(
      color: color ?? scheme.surface,
      shape: AppRadius.continuous(
        radius,
        side: border
            ? BorderSide(
                color: scheme.outlineVariant,
                width: AppGap.hairline,
              )
            : BorderSide.none,
      ),
    );

    final content = Padding(padding: padding, child: child);
    final wrapped = onTap == null
        ? DecoratedBox(decoration: decoration, child: content)
        : ApplePressable(
            onTap: onTap,
            enforceMinTarget: false,
            child: DecoratedBox(decoration: decoration, child: content),
          );

    return margin == null ? wrapped : Padding(padding: margin!, child: wrapped);
  }
}

/// 兼容旧 API：按下轻微缩放 + 触觉反馈。
///
/// 新代码请直接用 [ApplePressable]。
class PressScale extends StatelessWidget {
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.972,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return ApplePressable(
      onTap: onTap,
      scale: scale,
      enforceMinTarget: false,
      child: child,
    );
  }
}

/// 兼容旧 API 的小节标题，转发到 [AppleSectionHeader]。
///
/// 去掉了原来的彩色竖条——iOS 靠字号与留白分组，不靠装饰条。
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.action,
    this.padding = const EdgeInsets.only(bottom: AppGap.md),
  });

  final String title;
  final Widget? action;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return AppleSectionHeader(title: title, action: action, padding: padding);
  }
}
