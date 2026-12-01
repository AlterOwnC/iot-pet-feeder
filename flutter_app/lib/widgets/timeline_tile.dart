import 'package:material_ui/material_ui.dart';

import '../models/feed_event.dart';
import '../theme/tokens.dart';

/// 时间线上的一个节点。
///
/// 左侧圆点 + 贯穿竖线，最后一条不画竖线，避免线头悬空。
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
    final tint = _tint(scheme);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                const SizedBox(height: 5),
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: tint,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: tint.withValues(alpha: 0.28),
                      width: 3,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.4,
                      margin: const EdgeInsets.symmetric(vertical: 3),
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
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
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

  Color _tint(ColorScheme scheme) {
    switch (event.kind) {
      case EventKind.feedManual:
      case EventKind.feedScheduled:
        return scheme.primary;
      case EventKind.dryOn:
      case EventKind.dryOff:
        return scheme.secondary;
      case EventKind.lowBowl:
      case EventKind.lowWater:
        return const Color(0xFFD6A044);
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
