import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// 空状态：一个柔和的圆形容器 + 图标 + 一句解释。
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
    final size = compact ? 52.0 : 68.0;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? AppGap.lg : AppGap.huge),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.55),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: size * 0.42,
              color: scheme.primary.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: AppGap.md),
          Text(title, style: theme.textTheme.titleSmall),
          if (message != null) ...[
            const SizedBox(height: AppGap.xs),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppGap.xl),
              child: Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.6,
                ),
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
