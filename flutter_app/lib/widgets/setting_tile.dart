import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'apple_ui.dart';

/// 设置列表里的一行：彩色图标方块 + 标题 + 右侧内容。
///
/// 对齐 iOS「设置」App 的行规格：29×29 连续圆角彩色方块、17pt 标题、
/// 13pt 说明、右侧 14pt 灰色箭头，整行高度 ≥ 44pt。
class SettingTile extends StatelessWidget {
  const SettingTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tint,
    this.trailing,
    this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? tint;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = danger ? scheme.error : (tint ?? scheme.primary);

    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppGap.page,
        vertical: 11,
      ),
      child: Row(
        children: [
          Container(
            width: 29,
            height: 29,
            decoration: ShapeDecoration(
              color: color,
              shape: AppRadius.continuous(7),
            ),
            child: Icon(icon, size: 17, color: Colors.white),
          ),
          const SizedBox(width: AppGap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: danger ? scheme.error : scheme.onSurface,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 1),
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
          const SizedBox(width: AppGap.sm),
          if (trailing != null)
            trailing!
          else if (onTap != null)
            Icon(
              cupertino.CupertinoIcons.chevron_forward,
              size: 14,
              color: AppleColors.isDark(context)
                  ? AppPalette.tertiaryLabelDark
                  : AppPalette.tertiaryLabelLight,
            ),
        ],
      ),
    );

    if (onTap == null) return row;

    return ApplePressable(
      onTap: onTap,
      enforceMinTarget: false,
      semanticsLabel: subtitle == null ? title : '$title，$subtitle',
      child: row,
    );
  }
}

/// 一组设置行，行间自动加 0.5pt 细分割线（最后一行不加）。
///
/// 分割线左缩进 57pt，正好对齐标题文字（16 边距 + 29 图标 + 12 间距）。
class SettingGroup extends StatelessWidget {
  const SettingGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i != children.length - 1) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(left: 57),
            child: SizedBox(
              height: AppGap.hairline,
              child: ColoredBox(color: scheme.outlineVariant),
            ),
          ),
        );
      }
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}
