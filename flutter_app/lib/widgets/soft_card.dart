import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// 统一的卡片容器。
///
/// 浅色主题用极淡的暖色投影制造"纸片浮起"的感觉，深色主题不用投影，
/// 改用比底色亮一档的表面 + 一根发丝描边，避免深色下投影发灰。
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppGap.lg),
    this.color,
    this.onTap,
    this.radius = AppRadius.lg,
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final decoration = BoxDecoration(
      color: color ?? scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(radius),
      border: border
          ? Border.all(color: scheme.outlineVariant, width: 1)
          : null,
      boxShadow: isDark
          ? null
          : [
              BoxShadow(
                color: AppPalette.ember900.withValues(alpha: 0.045),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
    );

    final content = Padding(padding: padding, child: child);
    final wrapped = onTap == null
        ? DecoratedBox(decoration: decoration, child: content)
        : PressScale(
            onTap: onTap,
            child: DecoratedBox(decoration: decoration, child: content),
          );

    return margin == null ? wrapped : Padding(padding: margin!, child: wrapped);
  }
}

/// 按下时轻微缩放 + 触感反馈，替代 Material 水波纹。
class PressScale extends StatefulWidget {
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
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => _set(true),
      onTapUp: widget.onTap == null ? null : (_) => _set(false),
      onTapCancel: widget.onTap == null ? null : () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1,
        duration: AppMotion.fast,
        curve: AppMotion.ease,
        child: widget.child,
      ),
    );
  }
}

/// 小节标题：左侧一条短竖线 + 标题，右侧可放操作。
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
    final theme = Theme.of(context);
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: AppGap.sm),
          Expanded(
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          ?action,
        ],
      ),
    );
  }
}
