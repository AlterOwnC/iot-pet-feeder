import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// 空状态，对齐 iOS 的 ContentUnavailableView。
///
/// 一个 52pt 的灰色符号 + 17pt 标题 + 15pt 说明，居中排列，
/// 不用彩色圆底、不用插画——空状态的职责是"说明为什么空 + 下一步做什么"。
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final iconSize = compact ? 38.0 : 50.0;

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: compact ? AppGap.lg : AppGap.huge,
        horizontal: AppGap.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: iconSize,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
          ),
          SizedBox(height: compact ? AppGap.sm : AppGap.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          if (message != null) ...[
            const SizedBox(height: AppGap.xs),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: AppText.subhead.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: AppGap.lg),
            action!,
          ],
        ],
      ),
    );
  }
}
