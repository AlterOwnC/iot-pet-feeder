import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'soft_card.dart';

/// 环境指标卡：图标 + 名称 + 数值 + 单位。
///
/// 数值用 Title2（22/700）+ 等宽数字，刷新时不会左右抖动；
/// 图标底色只取 14% 的同色淡染，保持「一个强调色」的克制。
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.tint,
    this.footnote,
    this.onTap,
    this.warn = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color tint;
  final String? footnote;
  final VoidCallback? onTap;

  /// 数值进入警示区间时，数值本身染色
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final valueColor = warn ? scheme.error : scheme.onSurface;

    return SoftCard(
      onTap: onTap,
      radius: AppRadius.tileRadius,
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: ShapeDecoration(
                  color: tint.withValues(alpha: 0.14),
                  shape: AppRadius.continuous(7),
                ),
                child: Icon(icon, size: 14, color: tint),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.number(theme.textTheme.displaySmall)
                      .copyWith(color: valueColor),
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 3),
                Text(
                  unit,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
          if (footnote != null) ...[
            const SizedBox(height: 2),
            Text(
              footnote!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
