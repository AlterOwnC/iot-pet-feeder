import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/feed_event.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/apple_ui.dart';
import '../widgets/empty_state.dart';
import '../widgets/soft_card.dart';
import '../widgets/timeline_tile.dart';
import '../widgets/trend_chart.dart';

/// 记录页：温湿度趋势 + 事件时间线。
///
/// 版式照 Apple Health：顶部一张汇总卡（等宽数字），趋势图单独一张卡，
/// 事件用分组容器包住整条时间线，分段控件放在列表之前。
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

    final stats = state.weeklyStats;

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          cupertino.CupertinoSliverNavigationBar(
            largeTitle: const Text('记录'),
            border: null,
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppGap.page,
              AppGap.sm,
              AppGap.page,
              120,
            ),
            sliver: SliverList.list(
              children: [
                Text(
                  '环境趋势与每一次投喂都在这里',
                  style: AppText.subhead.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppGap.md),

                // ---------------- 汇总 ----------------
                _SummaryCard(
                  feeds: state.todayFeedCount,
                  grams: state.todayPortionCount * 10,
                  alerts: stats.alerts,
                ),

                const SizedBox(height: AppGap.lg),

                // ---------------- 趋势图 ----------------
                SoftCard(
                  border: false,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('温湿度趋势', style: AppText.headline),
                          const Spacer(),
                          Text(
                            '最近 24 小时',
                            style: AppText.caption1.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppGap.xs),
                      Row(
                        children: [
                          _ChartLegend(
                            color: scheme.primary,
                            label: '温度 ℃',
                          ),
                          const SizedBox(width: AppGap.lg),
                          _ChartLegend(
                            color: scheme.secondary,
                            label: '湿度 %',
                          ),
                        ],
                      ),
                      const SizedBox(height: AppGap.md),
                      if (tempPoints.isEmpty && humiPoints.isEmpty)
                        EmptyState(
                          compact: true,
                          icon: cupertino.CupertinoIcons.chart_bar,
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

                const SizedBox(height: AppGap.xxl),

                // ---------------- 筛选 ----------------
                AppleSectionHeader(
                  title: '事件',
                  subtitle: '共 ${events.length} 条',
                ),
                SizedBox(
                  width: double.infinity,
                  child: cupertino.CupertinoSlidingSegmentedControl<_Filter>(
                    groupValue: _filter,
                    backgroundColor: scheme.surfaceContainerHigh,
                    thumbColor: scheme.surface,
                    onValueChanged: (value) {
                      if (value == null || value == _filter) return;
                      services.HapticFeedback.selectionClick();
                      setState(() => _filter = value);
                    },
                    children: const {
                      _Filter.all: Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('全部'),
                      ),
                      _Filter.feed: Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('喂食'),
                      ),
                      _Filter.alert: Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('告警'),
                      ),
                    },
                  ),
                ),
                const SizedBox(height: AppGap.md),

                // ---------------- 时间线 ----------------
                if (events.isEmpty)
                  AppleGroupedSection(
                    margin: EdgeInsets.zero,
                    children: [
                      EmptyState(
                        icon: cupertino.CupertinoIcons.tray,
                        title: _filter == _Filter.all ? '还没有记录' : '没有符合条件的记录',
                        message: '去喂一次，或者让计划跑起来',
                      ),
                    ],
                  )
                else
                  AppleGroupedSection(
                    margin: EdgeInsets.zero,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Column(
                          children: _buildTimeline(context, events),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildTimeline(
    BuildContext context,
    List<FeedEvent> events,
  ) {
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
                Text(day, style: AppText.headline),
                const SizedBox(width: AppGap.sm),
                Text(
                  Fmt.weekday(event.time),
                  style: AppText.caption1.copyWith(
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

/// 顶部汇总卡：三格等宽数字，用发丝线分隔。
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.feeds,
    required this.grams,
    required this.alerts,
  });

  final int feeds;
  final int grams;
  final int alerts;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SoftCard(
      border: false,
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _SummaryItem(
                value: '$feeds',
                unit: '次',
                label: '今日喂食',
                color: scheme.primary,
              ),
            ),
            _Separator(color: scheme.outlineVariant),
            Expanded(
              child: _SummaryItem(
                value: '$grams',
                unit: 'g',
                label: '今日消耗',
                color: scheme.onSurface,
              ),
            ),
            _Separator(color: scheme.outlineVariant),
            Expanded(
              child: _SummaryItem(
                value: '$alerts',
                unit: '次',
                label: '近 7 天告警',
                color: alerts > 0 ? scheme.error : scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Separator extends StatelessWidget {
  const _Separator({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppGap.hairline,
      height: 30,
      child: ColoredBox(color: color),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.value,
    required this.unit,
    required this.label,
    required this.color,
  });

  final String value;
  final String unit;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: AppText.number(theme.textTheme.displaySmall)
                  .copyWith(color: color),
            ),
            const SizedBox(width: 2),
            Text(
              unit,
              style: AppText.caption1.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppText.caption1.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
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
          decoration: ShapeDecoration(
            color: color,
            shape: const StadiumBorder(),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppText.caption1.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
