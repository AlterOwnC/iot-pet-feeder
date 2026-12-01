import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/feed_event.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/empty_state.dart';
import '../widgets/soft_card.dart';
import '../widgets/timeline_tile.dart';
import '../widgets/trend_chart.dart';

/// 记录页：温湿度趋势 + 事件时间线。
class RecordsPage extends StatefulWidget {
  const RecordsPage({super.key});

  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

enum _Filter { all, feed, alert }

class _RecordsPageState extends State<RecordsPage> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final events = state.events.where((e) {
      switch (_filter) {
        case _Filter.all:
          return true;
        case _Filter.feed:
          return e.kind.isFeed;
        case _Filter.alert:
          return e.kind.isAlert;
      }
    }).toList();

    final tempPoints = state.history
        .where((s) => s.temp != null)
        .map((s) => TrendPoint(s.time, s.temp!))
        .toList();
    final humiPoints = state.history
        .where((s) => s.humi != null)
        .map((s) => TrendPoint(s.time, s.humi!))
        .toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppGap.page,
            AppGap.sm,
            AppGap.page,
            110,
          ),
          children: [
            Text('记录', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 3),
            Text(
              '环境趋势与每一次投喂都在这里',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppGap.xl),

            // ---------------- 趋势图 ----------------
            SoftCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('温湿度趋势', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      Text(
                        '最近 24 小时',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppGap.xs),
                  Row(
                    children: [
                      _ChartLegend(color: scheme.primary, label: '温度 ℃'),
                      const SizedBox(width: AppGap.lg),
                      _ChartLegend(color: scheme.secondary, label: '湿度 %'),
                    ],
                  ),
                  const SizedBox(height: AppGap.md),
                  if (tempPoints.isEmpty && humiPoints.isEmpty)
                    const EmptyState(
                      compact: true,
                      icon: Icons.show_chart_rounded,
                      title: '还没有采样',
                      message: '下拉刷新几次，趋势就会长出来',
                    )
                  else
                    TrendChart(
                      temperature: tempPoints,
                      humidity: humiPoints,
                    ),
                ],
              ),
            ),

            const SizedBox(height: AppGap.xl),

            // ---------------- 筛选 ----------------
            Row(
              children: [
                _FilterChip(
                  label: '全部',
                  selected: _filter == _Filter.all,
                  onTap: () => setState(() => _filter = _Filter.all),
                ),
                const SizedBox(width: AppGap.sm),
                _FilterChip(
                  label: '喂食',
                  selected: _filter == _Filter.feed,
                  onTap: () => setState(() => _filter = _Filter.feed),
                ),
                const SizedBox(width: AppGap.sm),
                _FilterChip(
                  label: '告警',
                  selected: _filter == _Filter.alert,
                  onTap: () => setState(() => _filter = _Filter.alert),
                ),
                const Spacer(),
                Text(
                  '${events.length} 条',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppGap.md),

            // ---------------- 时间线 ----------------
            if (events.isEmpty)
              SoftCard(
                padding: EdgeInsets.zero,
                child: EmptyState(
                  icon: Icons.inbox_rounded,
                  title: _filter == _Filter.all ? '还没有记录' : '没有符合条件的记录',
                  message: '去喂一次，或者让计划跑起来',
                ),
              )
            else
              ..._buildGroups(context, events),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildGroups(BuildContext context, List<FeedEvent> events) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final widgets = <Widget>[];
    String? currentDay;

    for (var i = 0; i < events.length; i++) {
      final event = events[i];
      final day = Fmt.dayLabel(event.time);
      if (day != currentDay) {
        currentDay = day;
        widgets.add(
          Padding(
            padding: EdgeInsets.only(
              top: widgets.isEmpty ? 0 : AppGap.lg,
              bottom: AppGap.md,
            ),
            child: Row(
              children: [
                Text(day, style: theme.textTheme.titleSmall),
                const SizedBox(width: AppGap.sm),
                Text(
                  Fmt.weekday(event.time),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      }
      final isLast = i == events.length - 1 ||
          Fmt.dayLabel(events[i + 1].time) != currentDay;
      widgets.add(TimelineTile(event: event, isLast: isLast));
    }
    return widgets;
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary
              : scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 14,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
