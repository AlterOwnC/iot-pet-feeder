import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/device_snapshot.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/apple_ui.dart';
import '../widgets/metric_tile.dart';
import '../widgets/ring_gauge.dart';
import '../widgets/soft_card.dart';
import '../widgets/status_pill.dart';

/// 首页：一眼看到「还剩多少粮、水够不够、环境是否正常」。
///
/// 版式取自 Apple Health / Fitness：折叠大标题 + 一张主指标卡 + 2×2 指标网格。
/// 主体数据用 [SliverFillRemaining] 在「导航栏以下、悬浮 Dock 以上」的
/// 可视区里垂直居中，正常状态下整页数据一屏看完，底部不会被 Dock 压住半截。
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onGoFeed});

  final VoidCallback onGoFeed;

  /// 悬浮 Dock 占掉的高度 + 一点呼吸位。
  static const double _dockClearance = 118;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final snap = state.snapshot;
    final online = snap?.online ?? false;
    final bowlLow = (snap?.hasReservoir ?? false) &&
        (snap?.bowlRatio ?? 1) < FeedSpec.lowBowlRatio;
    final waterLow = (snap?.hasWater ?? false) &&
        (snap?.waterRatio ?? 1) < FeedSpec.lowWaterRatio;

    // 今日口径只认「份数 × 10 g」：副标题与第 4 张卡片必须同源，
    // 否则「喂了 2 次」和「共 20 g / 30 g」会互相打架。
    final feedCount = state.todayFeedCount;
    final grams = state.todayPortionCount * 10;

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          cupertino.CupertinoSliverNavigationBar(
            largeTitle: Text(
              '${Fmt.greeting()}，${state.petName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            border: null,
            trailing: StatusPill(
              label: state.loading ? '同步中' : (online ? '在线' : '离线'),
              color: online ? AppleColors.greenInk(context) : scheme.error,
              pulse: online && !state.loading,
              dense: true,
            ),
          ),
          cupertino.CupertinoSliverRefreshControl(
            onRefresh: state.refresh,
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppGap.page,
                0,
                AppGap.page,
                _dockClearance,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TodayLine(feedCount: feedCount, grams: grams),
                    if (snap != null && !online) ...[
                      const SizedBox(height: AppGap.md),
                      _Banner(
                        icon: cupertino.CupertinoIcons.wifi_slash,
                        tone: AppleColors.redInk(context),
                        title: '设备离线',
                        message: '以下是最后一次上报的数据'
                            '（${Fmt.ago(snap.reportedAt)}）。离线状态下无法下发任何命令。',
                      ),
                    ],
                    if (state.error != null) ...[
                      const SizedBox(height: AppGap.md),
                      _Banner(
                        icon: cupertino.CupertinoIcons.exclamationmark_triangle,
                        tone: AppleColors.redInk(context),
                        title: '同步失败',
                        message: state.error!,
                        action: _BannerAction(
                          label: '重试',
                          color: AppleColors.blueInk(context),
                          onTap: state.refresh,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppGap.md),
                    _HeroCard(snapshot: snap, loading: state.loading),
                    if (bowlLow || waterLow) ...[
                      const SizedBox(height: AppGap.md),
                      _Banner(
                        icon: bowlLow
                            ? cupertino.CupertinoIcons.tray
                            : cupertino.CupertinoIcons.drop,
                        tone: AppleColors.orangeInk(context),
                        title: bowlLow ? '余粮不足' : '水位偏低',
                        message: bowlLow
                            ? '料桶还剩 ${Fmt.num0(snap?.bowlGram)} g，'
                                '约 ${snap?.remainingPortions ?? 0} 份，建议尽快补粮。'
                            : '水位只剩 '
                                '${(snap?.waterPercent ?? 0).toStringAsFixed(0)}%，建议及时加水。',
                      ),
                    ],
                    const SizedBox(height: AppGap.md),
                    _MetricGrid(
                      snapshot: snap,
                      feedCount: feedCount,
                      grams: grams,
                      onGoFeed: onGoFeed,
                    ),
                    if (state.demoMode) ...[
                      const SizedBox(height: AppGap.md),
                      Center(
                        child: Text(
                          '演示数据 · 在「我的」里可切换到真实设备',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 大标题下方的一行今日概览。
class _TodayLine extends StatelessWidget {
  const _TodayLine({required this.feedCount, required this.grams});

  final int feedCount;
  final int grams;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 10),
      child: Text(
        feedCount == 0 ? '今天还没喂过，记得按时开饭' : '今天已喂 $feedCount 次 · 共 $grams g',
        style: AppText.subhead.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// 主视觉卡：余量双环。
///
/// Apple Health 的做法是「一张白卡 + 一个巨大的数据点 + 极少的文字」，
/// 所以这里去掉渐变与阴影，只留环、中心数值和一条细分割线后的图例。
/// 环后铺一层极淡的奶油暖光，是整个首页唯一的「温度」。
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.snapshot, required this.loading});

  final DeviceSnapshot? snapshot;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final snap = snapshot;
    final hasRes = snap?.hasReservoir ?? false;
    final hasWater = snap?.hasWater ?? false;
    final bowlRatio = hasRes ? (snap?.bowlRatio ?? 0) : 0.0;
    final waterRatio = hasWater ? (snap?.waterRatio ?? 0) : 0.0;

    final centerValue = hasRes ? '${(bowlRatio * 100).round()}%' : '--';
    final centerLabel = hasRes ? '${Fmt.num0(snap?.bowlGram)} g' : '未接入';
    final centerHint =
        hasRes ? '约 ${snap?.remainingPortions ?? 0} 份' : '产品模型未定义';

    final cream = AppleColors.cream(context);

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                '料桶余量',
                style: AppText.subhead.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Text(
                loading ? '同步中…' : Fmt.ago(snap?.reportedAt),
                style: AppText.caption1.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Stack(
            alignment: Alignment.center,
            children: [
              // 温暖微光：只在大环背后，从中心向外线性淡出，不铺到卡片边上。
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          cream.withValues(
                            alpha: AppleColors.isDark(context) ? 0.14 : 0.34,
                          ),
                          cream.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.85],
                      ),
                    ),
                  ),
                ),
              ),
              RingGauge(
                size: 176,
                bowlRatio: bowlRatio,
                waterRatio: waterRatio,
                centerValue: centerValue,
                centerLabel: centerLabel,
                centerHint: centerHint,
                dimmed: !(snap?.online ?? false),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Divider(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Legend(
                  color: scheme.primary,
                  label: '料桶',
                  value: hasRes ? '${(bowlRatio * 100).round()}%' : '未接入',
                ),
              ),
              SizedBox(
                width: AppGap.hairline,
                height: 26,
                child: ColoredBox(color: scheme.outlineVariant),
              ),
              Expanded(
                child: _Legend(
                  color: scheme.secondary,
                  label: '饮水',
                  value: hasWater ? '${(waterRatio * 100).round()}%' : '未接入',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppText.footnote.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(value, style: AppText.number(theme.textTheme.titleMedium)),
      ],
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({
    required this.snapshot,
    required this.feedCount,
    required this.grams,
    required this.onGoFeed,
  });

  final DeviceSnapshot? snapshot;
  final int feedCount;

  /// 与顶部副标题同源的今日克数
  final int grams;

  final VoidCallback onGoFeed;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: MetricTile(
                icon: cupertino.CupertinoIcons.thermometer,
                label: '温度',
                value: Fmt.num1(snapshot?.temp),
                unit: '℃',
                tint: AppleColors.orange(context),
              ),
            ),
            const SizedBox(width: AppGap.md),
            Expanded(
              child: MetricTile(
                icon: cupertino.CupertinoIcons.drop,
                label: '湿度',
                value: Fmt.num0(snapshot?.humi),
                unit: '%',
                tint: AppleColors.teal(context),
                warn: (snapshot?.humi ?? 0) > 70,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: MetricTile(
                icon: cupertino.CupertinoIcons.speedometer,
                label: '气压',
                value: Fmt.num0(snapshot?.bmp),
                unit: 'hPa',
                tint: AppleColors.blue(context),
              ),
            ),
            const SizedBox(width: AppGap.md),
            Expanded(
              child: MetricTile(
                icon: cupertino.CupertinoIcons.flame,
                label: '今日喂食',
                value: '$feedCount',
                unit: '次',
                tint: AppleColors.green(context),
                footnote: '共 $grams g',
                onTap: onGoFeed,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 提示条：语义浅底 + Ink 前景，无描边、无投影。
class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.tone,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final Color tone;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: ShapeDecoration(
        color: tone.withValues(alpha: isDark ? 0.18 : 0.10),
        shape: AppRadius.continuous(AppRadius.xl),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: tone),
          const SizedBox(width: AppGap.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppText.subhead.copyWith(
                    color: tone,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: AppGap.xs),
            action!,
          ],
        ],
      ),
    );
  }
}

class _BannerAction extends StatelessWidget {
  const _BannerAction({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ApplePressable(
      onTap: onTap,
      haptic: false,
      enforceMinTarget: false,
      semanticsLabel: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(
          label,
          style: AppText.subhead.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
