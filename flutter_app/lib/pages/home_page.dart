import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/device_snapshot.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/metric_tile.dart';
import '../widgets/ring_gauge.dart';
import '../widgets/soft_card.dart';
import '../widgets/status_pill.dart';

/// 首页：一眼看到「还剩多少粮、水够不够、环境是否正常、下次什么时候喂」。
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onGoFeed});

  final VoidCallback onGoFeed;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final snap = state.snapshot;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final online = snap?.online ?? false;
    final bowlLow = (snap?.hasReservoir ?? false) &&
        (snap?.bowlRatio ?? 1) < FeedSpec.lowBowlRatio;
    final waterLow = (snap?.hasWater ?? false) &&
        (snap?.waterRatio ?? 1) < FeedSpec.lowWaterRatio;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: state.refresh,
          color: scheme.primary,
          backgroundColor: scheme.surfaceContainerLowest,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppGap.page,
              AppGap.sm,
              AppGap.page,
              110,
            ),
            children: [
              _Header(
                greeting: Fmt.greeting(),
                petName: state.petName,
                feedCount: state.todayFeedCount,
                grams: state.todayPortionCount * 10,
                online: online,
                syncing: state.loading,
              ),
              const SizedBox(height: AppGap.lg),
              if (snap != null && !online) ...[
                _NoticeCard(
                  icon: Icons.cloud_off_rounded,
                  tone: scheme.error,
                  title: '设备离线',
                  message:
                      '以下是最后一次上报的数据（${Fmt.ago(snap.reportedAt)}）。'
                      '离线状态下无法下发任何命令。',
                ),
                const SizedBox(height: AppGap.md),
              ],
              if (state.error != null) ...[
                _NoticeCard(
                  icon: Icons.error_outline_rounded,
                  tone: scheme.error,
                  title: '同步失败',
                  message: state.error!,
                  action: TextButton(
                    onPressed: state.refresh,
                    child: const Text('重试'),
                  ),
                ),
                const SizedBox(height: AppGap.md),
              ],
              _HeroCard(snapshot: snap, loading: state.loading),
              if (bowlLow || waterLow) ...[
                const SizedBox(height: AppGap.md),
                _NoticeCard(
                  icon: bowlLow
                      ? Icons.inventory_2_outlined
                      : Icons.water_drop_outlined,
                  tone: const Color(0xFF9A6A16),
                  title: bowlLow ? '余粮不足' : '水位偏低',
                  message: bowlLow
                      ? '料桶还剩 ${Fmt.num0(snap?.bowlGram)} g，约 ${snap?.remainingPortions ?? 0} 份，建议尽快补粮。'
                      : '水位只剩 ${(snap?.waterPercent ?? 0).toStringAsFixed(0)}%，建议及时加水。',
                ),
              ],
              const SizedBox(height: AppGap.lg),
              _MetricGrid(snapshot: snap, feedCount: state.todayFeedCount),
              const SizedBox(height: AppGap.lg),
              _UpcomingCard(state: state, onTap: onGoFeed),
              const SizedBox(height: AppGap.md),
              _DryCard(state: state),
              if (state.demoMode) ...[
                const SizedBox(height: AppGap.lg),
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
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.greeting,
    required this.petName,
    required this.feedCount,
    required this.grams,
    required this.online,
    required this.syncing,
  });

  final String greeting;
  final String petName;
  final int feedCount;
  final int grams;
  final bool online;
  final bool syncing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$greeting，$petName',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 3),
              Text(
                feedCount == 0
                    ? '今天还没喂过，记得按时开饭'
                    : '今天已喂 $feedCount 次 · 共 $grams g',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppGap.md),
        StatusPill(
          label: syncing ? '同步中' : (online ? '在线' : '离线'),
          color: online ? AppPalette.sage600 : scheme.error,
          pulse: online && !syncing,
        ),
      ],
    );
  }
}

/// 主视觉卡：余量双环。
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.snapshot, required this.loading});

  final DeviceSnapshot? snapshot;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final snap = snapshot;
    final hasRes = snap?.hasReservoir ?? false;
    final hasWater = snap?.hasWater ?? false;
    final bowlRatio = hasRes ? (snap?.bowlRatio ?? 0) : 0.0;
    final waterRatio = hasWater ? (snap?.waterRatio ?? 0) : 0.0;

    final centerValue = hasRes
        ? '${(bowlRatio * 100).round()}%'
        : '--';
    final centerLabel = hasRes ? '${Fmt.num0(snap?.bowlGram)} g' : '未接入';
    final centerHint = hasRes ? '约 ${snap?.remainingPortions ?? 0} 份' : '产品模型未定义';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  scheme.primaryContainer.withValues(alpha: 0.55),
                  scheme.surfaceContainerLow,
                ]
              : [
                  AppPalette.ember50,
                  scheme.surfaceContainerLowest,
                ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: AppPalette.ember900.withValues(alpha: 0.06),
                  blurRadius: 26,
                  offset: const Offset(0, 10),
                ),
              ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.inventory_2_rounded,
                size: 16,
                color: scheme.primary,
              ),
              const SizedBox(width: 6),
              Text('料桶余量', style: theme.textTheme.titleSmall),
              const Spacer(),
              Text(
                loading ? '同步中…' : Fmt.ago(snap?.reportedAt),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppGap.md),
          RingGauge(
            size: 196,
            bowlRatio: bowlRatio,
            waterRatio: waterRatio,
            centerValue: centerValue,
            centerLabel: centerLabel,
            centerHint: centerHint,
            dimmed: !(snap?.online ?? false),
          ),
          const SizedBox(height: AppGap.md),
          Row(
            children: [
              Expanded(
                child: _Legend(
                  color: scheme.primary,
                  label: '料桶',
                  value: hasRes
                      ? '${(bowlRatio * 100).round()}%'
                      : '未接入',
                ),
              ),
              Container(
                width: 1,
                height: 26,
                color: scheme.outlineVariant,
              ),
              Expanded(
                child: _Legend(
                  color: scheme.secondary,
                  label: '饮水',
                  value: hasWater
                      ? '${(waterRatio * 100).round()}%'
                      : '未接入',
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
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(value, style: theme.textTheme.titleSmall),
      ],
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.snapshot, required this.feedCount});

  final DeviceSnapshot? snapshot;
  final int feedCount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: MetricTile(
                icon: Icons.thermostat_rounded,
                label: '温度',
                value: Fmt.num1(snapshot?.temp),
                unit: '℃',
                tint: AppPalette.ember500,
              ),
            ),
            const SizedBox(width: AppGap.md),
            Expanded(
              child: MetricTile(
                icon: Icons.water_drop_rounded,
                label: '湿度',
                value: Fmt.num0(snapshot?.humi),
                unit: '%',
                tint: AppPalette.sage500,
                warn: (snapshot?.humi ?? 0) > 70,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppGap.md),
        Row(
          children: [
            Expanded(
              child: MetricTile(
                icon: Icons.speed_rounded,
                label: '气压',
                value: Fmt.num0(snapshot?.bmp),
                unit: 'hPa',
                tint: AppPalette.honey500,
              ),
            ),
            const SizedBox(width: AppGap.md),
            Expanded(
              child: MetricTile(
                icon: Icons.restaurant_rounded,
                label: '今日喂食',
                value: '$feedCount',
                unit: '次',
                tint: scheme.primary,
                footnote: '共 ${feedCount * 10} g',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({required this.state, required this.onTap});

  final AppState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final upcoming = state.upcoming;

    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      color: scheme.primaryContainer.withValues(alpha: 0.42),
      border: false,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              Icons.schedule_rounded,
              size: 20,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: AppGap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '下次喂食',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                if (upcoming == null)
                  Text('暂无启用计划', style: theme.textTheme.titleSmall)
                else
                  Text(
                    '${upcoming.plan.timeLabel} · ${upcoming.plan.portions} 份',
                    style: theme.textTheme.titleMedium,
                  ),
              ],
            ),
          ),
          if (upcoming != null)
            Text(
              '还有 ${Fmt.countdown(upcoming.remaining)}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.primary,
              ),
            )
          else
            Icon(Icons.chevron_right_rounded, color: scheme.primary),
        ],
      ),
    );
  }
}

class _DryCard extends StatelessWidget {
  const _DryCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final snap = state.snapshot;
    final humi = snap?.humi;
    final dryOn = snap?.dryOn ?? false;
    final online = snap?.online ?? false;

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: scheme.secondaryContainer.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              dryOn ? Icons.air_rounded : Icons.air_outlined,
              size: 20,
              color: scheme.onSecondaryContainer,
            ),
          ),
          const SizedBox(width: AppGap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('料仓干燥', style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  !online
                      ? '设备离线，无法控制'
                      : dryOn
                          ? '运行中 · 湿度 ${Fmt.num0(humi)}%'
                          : state.dryAuto
                              ? '自动待机 · 高于 ${state.dryThreshold.toStringAsFixed(0)}% 启动'
                              : '已关闭 · 手动模式',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Transform.scale(
            scale: 0.86,
            child: Switch(
              value: dryOn,
              onChanged: online
                  ? (value) async {
                      try {
                        await state.setDry(value);
                      } catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('$e')),
                        );
                      }
                    }
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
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
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: tone.withValues(alpha: 0.22)),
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
                  style: theme.textTheme.titleSmall?.copyWith(color: tone),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
