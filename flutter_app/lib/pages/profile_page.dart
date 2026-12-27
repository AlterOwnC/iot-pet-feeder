import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';

import '../data/demo_repository.dart';
import '../main.dart';
import '../models/credentials.dart';
import '../services/credential_store.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/apple_ui.dart';
import '../widgets/setting_tile.dart';
import '../widgets/soft_card.dart';
import '../widgets/status_pill.dart';
import 'diagnostics_page.dart';
import 'pet_profile_page.dart';
import 'settings_page.dart';

/// 我的：设备信息、宠物档案、外观、接入设置与诊断。
///
/// 结构照 iOS 设置：大标题 + 若干 InsetGrouped 分组，每个分组首行是身份卡。
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final snap = state.snapshot;
    final stats = state.weeklyStats;

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          cupertino.CupertinoSliverNavigationBar(
            largeTitle: const Text('我的'),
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
                // ---------------- 宠物档案 ----------------
                ApplePressable(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PetProfilePage(),
                    ),
                  ),
                  enforceMinTarget: false,
                  semanticsLabel: '${state.petName} 的档案',
                  child: SoftCard(
                    border: false,
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            // 奶油黄：整页唯一的暖色，只给宠物头像
                            color: AppleColors.cream(context),
                            shape: const CircleBorder(),
                          ),
                          child: Text(
                            state.petName.isEmpty
                                ? '🐾'
                                : state.petName.substring(0, 1),
                            style: AppText.title2.copyWith(
                              color: AppleColors.creamInk(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppGap.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.petName,
                                style: AppText.headline,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${state.petBreed} · ${state.petWeight} kg · '
                                '${Fmt.ageLabel(state.petBirth)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.footnote.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          cupertino.CupertinoIcons.chevron_forward,
                          size: 14,
                          color: AppleColors.isDark(context)
                              ? AppPalette.tertiaryLabelDark
                              : AppPalette.tertiaryLabelLight,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppGap.lg),

                // ---------------- 设备 ----------------
                AppleGroupedSection(
                  header: '设备',
                  margin: EdgeInsets.zero,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: ShapeDecoration(
                                  color: scheme.primary,
                                  shape: AppRadius.continuous(11),
                                ),
                                child: Icon(
                                  cupertino.CupertinoIcons.house_alt,
                                  size: 22,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: AppGap.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      state.deviceName,
                                      style: AppText.headline,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'PF-01 · 固件 v1.2.0',
                                      style: AppText.footnote.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              StatusPill(
                                label: snap?.statusLabel ?? '未知',
                                color: (snap?.online ?? false)
                                    ? AppleColors.greenInk(context)
                                    : scheme.error,
                                dense: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppGap.md),
                          SizedBox(
                            height: AppGap.hairline,
                            child: ColoredBox(color: scheme.outlineVariant),
                          ),
                          const SizedBox(height: AppGap.md),
                          Row(
                            children: [
                              _MiniStat(
                                label: '最后上报',
                                value: Fmt.ago(snap?.reportedAt),
                              ),
                              _MiniDivider(color: scheme.outlineVariant),
                              _MiniStat(
                                label: '数据源',
                                value: state.demoMode ? '演示' : '云端',
                              ),
                              _MiniDivider(color: scheme.outlineVariant),
                              _MiniStat(
                                label: '计划数',
                                value: '${state.plans.length}',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppGap.lg),

                // ---------------- 本周概览 ----------------
                AppleGroupedSection(
                  header: '本周概览',
                  footer: '近 7 天，含定时与手动投喂',
                  margin: EdgeInsets.zero,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: _StatBlock(
                                value: '${stats.feeds}',
                                unit: '次',
                                label: '喂食',
                                color: scheme.primary,
                              ),
                            ),
                            _MiniDivider(color: scheme.outlineVariant),
                            Expanded(
                              child: _StatBlock(
                                value: '${stats.grams}',
                                unit: 'g',
                                label: '消耗',
                                color: scheme.onSurface,
                              ),
                            ),
                            _MiniDivider(color: scheme.outlineVariant),
                            Expanded(
                              child: _StatBlock(
                                value: '${stats.alerts}',
                                unit: '次',
                                label: '告警',
                                color: stats.alerts > 0
                                    ? scheme.error
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppGap.lg),

                // ---------------- 外观 ----------------
                AppleGroupedSection(
                  header: '外观',
                  margin: EdgeInsets.zero,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 29,
                                height: 29,
                                decoration: ShapeDecoration(
                                  color: AppleColors.indigo(context),
                                  shape: AppRadius.continuous(7),
                                ),
                                child: Icon(
                                  cupertino.CupertinoIcons.paintbrush,
                                  size: 17,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: AppGap.md),
                              Expanded(
                                child: Text(
                                  '主题外观',
                                  style: theme.textTheme.bodyLarge,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppGap.md),
                          SizedBox(
                            width: double.infinity,
                            child: cupertino.CupertinoSlidingSegmentedControl<
                                ThemeMode>(
                              groupValue: state.themeMode,
                              backgroundColor: scheme.surfaceContainerHigh,
                              thumbColor: scheme.surface,
                              onValueChanged: (mode) {
                                if (mode == null || mode == state.themeMode) {
                                  return;
                                }
                                services.HapticFeedback.selectionClick();
                                state.setThemeMode(mode);
                              },
                              children: const {
                                ThemeMode.light: Padding(
                                  padding: EdgeInsets.symmetric(vertical: 6),
                                  child: Text('浅色'),
                                ),
                                ThemeMode.dark: Padding(
                                  padding: EdgeInsets.symmetric(vertical: 6),
                                  child: Text('深色'),
                                ),
                                ThemeMode.system: Padding(
                                  padding: EdgeInsets.symmetric(vertical: 6),
                                  child: Text('系统'),
                                ),
                              },
                            ),
                          ),
                          const SizedBox(height: AppGap.sm),
                          Text(
                            '「系统」跟随 iOS 的外观设置自动切换',
                            style: AppText.caption1.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppGap.lg),

                // ---------------- 设备与接入 ----------------
                AppleGroupedSection(
                  header: '设备与接入',
                  margin: EdgeInsets.zero,
                  dividerInset: 57,
                  children: [
                    SettingTile(
                      icon: cupertino.CupertinoIcons.cloud,
                      title: '接入设置',
                      subtitle: state.canUseCloud
                          ? (state.demoMode
                              ? '已配置凭据 · 关闭演示模式后读取真实设备'
                              : '已配置华为云凭据')
                          : '未配置，当前使用演示数据',
                      tint: AppleColors.blue(context),
                      onTap: () => _openSettings(context, state),
                    ),
                    SettingTile(
                      icon: cupertino.CupertinoIcons.wand_stars,
                      title: '演示模式',
                      subtitle: state.canUseCloud
                          ? '用本地模拟数据展示全部界面状态'
                          : '需先填写接入信息才能切换到真实设备',
                      tint: AppleColors.orange(context),
                      trailing: Semantics(
                        label: '演示模式开关',
                        child: cupertino.CupertinoSwitch(
                          value: state.demoMode,
                          onChanged: state.canUseCloud
                              ? (v) {
                                  services.HapticFeedback.selectionClick();
                                  state.setDemoMode(v);
                                }
                              : null,
                        ),
                      ),
                    ),
                    if (state.demoMode)
                      SettingTile(
                        icon: cupertino.CupertinoIcons.slider_horizontal_3,
                        title: '演示场景',
                        subtitle: '切换设备状态，查看界面分支',
                        tint: AppleColors.purple(context),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              state.scenario.label,
                              style: AppText.footnote.copyWith(
                                color: AppleColors.blueInk(context),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              cupertino.CupertinoIcons.chevron_forward,
                              size: 14,
                              color: AppleColors.isDark(context)
                                  ? AppPalette.tertiaryLabelDark
                                  : AppPalette.tertiaryLabelLight,
                            ),
                          ],
                        ),
                        onTap: () => _pickScenario(context, state),
                      ),
                    SettingTile(
                      icon: cupertino.CupertinoIcons.list_bullet,
                      title: '诊断日志',
                      subtitle: '查看请求记录与数据源信息',
                      tint: scheme.onSurfaceVariant,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const DiagnosticsPage(),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppGap.xl),
                Center(
                  child: Column(
                    children: [
                      Text(
                        '宠物喂食机 · 毕业设计',
                        style: AppText.caption1.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'RK2206 + STM32F103 + Flutter',
                        style: AppText.caption1.copyWith(
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSettings(BuildContext context, AppState state) async {
    final result = await Navigator.of(context).push<HwCredentials>(
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          store: CredentialStore(),
          initial: state.credentials,
          onCleared: () async {
            await state.setDemoMode(true);
            await state.updateCredentials(null);
          },
        ),
      ),
    );
    if (result != null) {
      await state.updateCredentials(result);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('接入信息已更新')),
        );
      }
    }
  }

  Future<void> _pickScenario(BuildContext context, AppState state) async {
    final picked = await showModalBottomSheet<DemoScenario>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppGap.page,
              0,
              AppGap.page,
              AppGap.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: AppGap.md),
                  child: Text('演示场景', style: AppText.headline),
                ),
                for (final scenario in DemoScenario.values)
                  ListTile(
                    onTap: () => Navigator.of(context).pop(scenario),
                    contentPadding: EdgeInsets.zero,
                    minVerticalPadding: 8,
                    leading: Icon(
                      scenario == state.scenario
                          ? cupertino.CupertinoIcons.checkmark_circle_fill
                          : cupertino.CupertinoIcons.circle,
                      color: scenario == state.scenario
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    title: Text(
                      scenario.label,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (picked != null) {
      await state.setScenario(picked);
    }
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.number(theme.textTheme.bodyLarge).copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: AppText.caption1.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _MiniDivider extends StatelessWidget {
  const _MiniDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppGap.hairline,
      height: 26,
      child: ColoredBox(color: color),
    );
  }
}

class _StatBlock extends StatelessWidget {
  const _StatBlock({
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
            const SizedBox(width: 1),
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
