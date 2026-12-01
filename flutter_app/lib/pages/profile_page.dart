import 'package:material_ui/material_ui.dart';

import '../data/demo_repository.dart';
import '../main.dart';
import '../models/credentials.dart';
import '../services/credential_store.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/setting_tile.dart';
import '../widgets/soft_card.dart';
import '../widgets/status_pill.dart';
import 'diagnostics_page.dart';
import 'pet_profile_page.dart';
import 'settings_page.dart';

/// 我的：设备信息、宠物档案、接入设置与诊断。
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
            Text('我的', style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppGap.lg),

            // ---------------- 设备卡 ----------------
            SoftCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          Icons.smart_toy_rounded,
                          size: 24,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: AppGap.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.deviceName,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'PF-01 · 固件 v1.2.0',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusPill(
                        label: snap?.statusLabel ?? '未知',
                        color: (snap?.online ?? false)
                            ? AppPalette.sage600
                            : scheme.error,
                        dense: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppGap.md),
                  Divider(color: scheme.outlineVariant, height: 1),
                  const SizedBox(height: AppGap.md),
                  Row(
                    children: [
                      _MiniStat(
                        label: '最后上报',
                        value: Fmt.ago(snap?.reportedAt),
                      ),
                      Container(width: 1, height: 26, color: scheme.outlineVariant),
                      _MiniStat(
                        label: '数据源',
                        value: state.demoMode ? '演示' : '云端',
                      ),
                      Container(width: 1, height: 26, color: scheme.outlineVariant),
                      _MiniStat(
                        label: '计划数',
                        value: '${state.plans.length}',
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppGap.md),

            // ---------------- 宠物卡 ----------------
            SoftCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PetProfilePage()),
              ),
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      state.petName.isEmpty
                          ? '🐾'
                          : state.petName.substring(0, 1),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppGap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(state.petName, style: theme.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          '${state.petBreed} · ${state.petWeight} kg · '
                          '${Fmt.ageLabel(state.petBirth)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: scheme.outline,
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppGap.md),

            // ---------------- 周概览 ----------------
            SoftCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('本周概览', style: theme.textTheme.titleSmall),
                      const Spacer(),
                      Text(
                        '近 7 天',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppGap.md),
                  Row(
                    children: [
                      Expanded(
                        child: _StatBlock(
                          value: '${stats.feeds}',
                          unit: '次',
                          label: '喂食',
                          color: scheme.primary,
                        ),
                      ),
                      Expanded(
                        child: _StatBlock(
                          value: '${stats.grams}',
                          unit: 'g',
                          label: '消耗',
                          color: scheme.secondary,
                        ),
                      ),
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
                ],
              ),
            ),

            const SizedBox(height: AppGap.xl),

            // ---------------- 设置 ----------------
            const SectionHeader(title: '设备与接入'),
            SoftCard(
              padding: EdgeInsets.zero,
              child: SettingGroup(
                children: [
                  SettingTile(
                    icon: Icons.cloud_outlined,
                    title: '接入设置',
                    subtitle: state.canUseCloud
                        ? (state.demoMode
                            ? '已配置凭据 · 关闭演示模式后读取真实设备'
                            : '已配置华为云凭据')
                        : '未配置，当前使用演示数据',
                    tint: scheme.secondary,
                    onTap: () => _openSettings(context, state),
                  ),
                  SettingTile(
                    icon: Icons.science_outlined,
                    title: '演示模式',
                    subtitle: state.canUseCloud
                        ? '用本地模拟数据展示全部界面状态'
                        : '需先填写接入信息才能切换到真实设备',
                    tint: const Color(0xFF9A6A16),
                    trailing: Transform.scale(
                      scale: 0.86,
                      child: Switch(
                        value: state.demoMode,
                        onChanged: state.canUseCloud
                            ? (v) => state.setDemoMode(v)
                            : null,
                      ),
                    ),
                  ),
                  if (state.demoMode)
                    SettingTile(
                      icon: Icons.tune_rounded,
                      title: '演示场景',
                      subtitle: '切换设备状态，查看界面分支',
                      tint: scheme.primary,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            state.scenario.label,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.primary,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: scheme.outline,
                          ),
                        ],
                      ),
                      onTap: () => _pickScenario(context, state),
                    ),
                  SettingTile(
                    icon: Icons.receipt_long_outlined,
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
            ),

            const SizedBox(height: AppGap.xl),
            Center(
              child: Column(
                children: [
                  Text(
                    '宠物喂食机 · 毕业设计',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'RK2206 + STM32F103 + Flutter',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.outline,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSettings(BuildContext context, AppState state) async {
    final result = await Navigator.of(context).push<HwCredentials>(
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          store: CredentialStore(),
          initial: state.credentials,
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
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppGap.xl,
              AppGap.sm,
              AppGap.xl,
              AppGap.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('演示场景', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppGap.md),
                for (final scenario in DemoScenario.values)
                  ListTile(
                    onTap: () => Navigator.of(context).pop(scenario),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      scenario == state.scenario
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: scenario == state.scenario
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                    ),
                    title: Text(scenario.label),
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
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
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
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 1),
            Text(
              unit,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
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
