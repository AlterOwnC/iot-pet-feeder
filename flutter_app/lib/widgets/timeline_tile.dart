import 'package:material_ui/material_ui.dart';

import '../models/feed_event.dart';
import '../theme/tokens.dart';
import 'apple_ui.dart';

/// 时间线上的一个节点。
///
/// 左侧语义色圆点 + 0.5pt 贯穿竖线，最后一条不画竖线，避免线头悬空。
/// 文字层级照 iOS 列表：事件名 15/600，说明 13/400 次级灰，时间 12 等宽。
class TimelineTile extends StatelessWidget {
  const TimelineTile({
    super.key,
    required this.event,
    required this.isLast,
  });

  final FeedEvent event;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = _tint(context, scheme);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 20,
            child: Column(
              children: [
                const SizedBox(height: 5),
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: tint,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: AppGap.hairline,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: scheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppGap.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : AppGap.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(event.title, style: theme.textTheme.titleSmall),
                        if (event.detail.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            event.detail,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppGap.sm),
                  Text(
                    _clock(event.time),
                    style: AppText.number(theme.textTheme.labelSmall).copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _tint(BuildContext context, ColorScheme scheme) {
    switch (event.kind) {
      case EventKind.feedManual:
      case EventKind.feedScheduled:
        return scheme.primary;
      case EventKind.dryOn:
      case EventKind.dryOff:
        return scheme.secondary;
      case EventKind.lowBowl:
      case EventKind.lowWater:
        return AppleColors.orange(context);
      case EventKind.deviceOffline:
      case EventKind.error:
        return scheme.error;
      case EventKind.deviceOnline:
        return scheme.outline;
    }
  }

  static String _clock(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}';
  }
}
