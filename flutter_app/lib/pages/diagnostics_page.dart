import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/apple_ui.dart';
import '../widgets/soft_card.dart';
import '../widgets/status_pill.dart';

/// 诊断：数据源、凭据摘要、最近事件、原始快照。
///
/// 答辩排查问题用。版式照 iOS「设置 → 通用 → 关于」：
/// 顶部状态卡 + 若干分组 + 开发者控制台风格的等宽代码块。
class DiagnosticsPage extends StatelessWidget {
  const DiagnosticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final creds = state.credentials;
    final snap = state.snapshot;
    final json = _buildJson(state);

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          cupertino.CupertinoSliverNavigationBar(
            largeTitle: const Text('诊断'),
            border: null,
            trailing: cupertino.CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: state.loading
                  ? null
                  : () {
                      services.HapticFeedback.selectionClick();
                      state.refresh();
                    },
              child: Icon(
                cupertino.CupertinoIcons.arrow_clockwise,
                size: 22,
                color: state.loading
                    ? scheme.onSurfaceVariant
                    : AppleColors.blueInk(context),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppGap.page,
              AppGap.sm,
              AppGap.page,
              AppGap.huge,
            ),
            sliver: SliverList.list(
              children: [
                // ---------------- 概览 ----------------
                _StatusCard(state: state),
                if (state.error != null) ...[
                  const SizedBox(height: AppGap.md),
                  _ErrorBanner(message: state.error!),
                ],
                const SizedBox(height: AppGap.lg),

                // ---------------- 连接 ----------------
                AppleGroupedSection(
                  header: '连接',
                  margin: EdgeInsets.zero,
                  dividerInset: 100,
                  children: [
                    _InfoRow(label: '数据源', value: state.sourceLabel),
                    _InfoRow(
                      label: '设备状态',
                      value: snap?.statusLabel ?? '未知',
                      trailing: StatusPill(
                        label: (snap?.online ?? false) ? '在线' : '离线',
                        color: (snap?.online ?? false)
                            ? AppleColors.greenInk(context)
                            : scheme.error,
                        dense: true,
                      ),
                    ),
                    _InfoRow(
                      label: '支持喂食',
                      value: state.supportsFeeding ? '是' : '否（产品模型未定义）',
                    ),
                    _InfoRow(
                      label: '最近同步',
                      value: state.lastSync == null
                          ? '尚未同步'
                          : Fmt.clockSec(state.lastSync),
                      mono: true,
                    ),
                  ],
                ),

                const SizedBox(height: AppGap.lg),

                // ---------------- 操作 ----------------
                AppleGroupedSection(
                  header: '操作',
                  footer: '复制的内容包含连接信息、凭据摘要与设备快照 JSON，'
                      '不含密码。',
                  margin: EdgeInsets.zero,
                  dividerInset: 57,
                  children: [
                    _ActionRow(
                      icon: cupertino.CupertinoIcons.arrow_clockwise,
                      tint: AppleColors.blue(context),
                      label: '重新探测',
                      busy: state.loading,
                      onTap: state.loading
                          ? null
                          : () {
                              services.HapticFeedback.selectionClick();
                              state.refresh();
                            },
                    ),
                    _ActionRow(
                      icon: cupertino.CupertinoIcons.doc_on_doc,
                      tint: AppleColors.indigo(context),
                      label: '复制诊断信息',
                      onTap: () => _copy(context, state, json),
                    ),
                  ],
                ),

                const SizedBox(height: AppGap.lg),

                // ---------------- 凭据 ----------------
                AppleGroupedSection(
                  header: '凭据摘要',
                  footer: creds == null
                      ? '当前运行在演示模式，所有数据由本地模拟生成。'
                      : '密码不会出现在任何界面与复制内容中。',
                  margin: EdgeInsets.zero,
                  dividerInset: 100,
                  children: [
                    if (creds == null)
                      const _EmptyRow(text: '尚未填写华为云凭据')
                    else ...[
                      _InfoRow(label: '账号名', value: creds.domainName),
                      _InfoRow(label: 'IAM 用户', value: creds.userName),
                      _InfoRow(label: '设备 ID', value: creds.deviceId),
                      _InfoRow(
                        label: '应用域名',
                        value:
                            creds.endpoint.isEmpty ? '（自动推导）' : creds.endpoint,
                        mono: true,
                      ),
                      _InfoRow(
                        label: 'Instance',
                        value: creds.instanceId.isEmpty
                            ? '（不发送）'
                            : creds.instanceId,
                        mono: true,
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: AppGap.lg),

                // ---------------- 最近事件 ----------------
                AppleGroupedSection(
                  header: '最近事件',
                  footer: state.events.isEmpty ? null : '只显示最近 12 条。',
                  margin: EdgeInsets.zero,
                  dividerInset: 100,
                  children: [
                    if (state.events.isEmpty)
                      const _EmptyRow(text: '暂无记录')
                    else
                      for (final event in state.events.take(12))
                        _EventRow(
                          clock: Fmt.clock(event.time),
                          title: event.title,
                          detail: event.detail,
                        ),
                  ],
                ),

                const SizedBox(height: AppGap.lg),

                // ---------------- 原始快照 ----------------
                _CodeBlock(
                  title: '设备快照 · JSON',
                  code: json,
                  onCopy: () => _copy(context, state, json),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copy(BuildContext context, AppState state, String json) async {
    final text = '宠物喂食机 · 诊断信息\n'
        '导出时间：${DateTime.now().toIso8601String()}\n'
        '数据源：${state.sourceLabel}\n'
        '设备状态：${state.snapshot?.statusLabel ?? '未知'}\n'
        '最近同步：${Fmt.clockSec(state.lastSync)}\n'
        '错误：${state.error ?? '无'}\n\n'
        '$json';
    await services.Clipboard.setData(services.ClipboardData(text: text));
    if (!context.mounted) return;
    services.HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('诊断信息已复制')),
    );
  }

  String _buildJson(AppState state) {
    final snap = state.snapshot;
    final data = <String, dynamic>{
      'source': state.sourceLabel,
      'demoMode': state.demoMode,
      'scenario': state.scenario.label,
      'supportsFeeding': state.supportsFeeding,
      'lastSync': state.lastSync?.toIso8601String(),
      'error': state.error,
      'device': snap == null
          ? null
          : <String, dynamic>{
              'online': snap.online,
              'status': snap.statusLabel,
              'temp': snap.temp,
              'humi': snap.humi,
              'bmp': snap.bmp,
              'bowlGram': snap.bowlGram,
              'waterPercent': snap.waterPercent,
              'dryOn': snap.dryOn,
              'reportedAt': snap.reportedAt?.toIso8601String(),
            },
      'plans': _plansJson(state),
      'events': state.events.take(5).map((e) => e.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  List<Map<String, dynamic>> _plansJson(AppState state) {
    return state.plans.map((plan) {
      final days = plan.weekdays.toList()..sort();
      return <String, dynamic>{
        'id': plan.id,
        'time': plan.timeLabel,
        'portions': plan.portions,
        'weekdays': days,
        'enabled': plan.enabled,
      };
    }).toList();
  }
}

/// 顶部概览：数据源 + 设备状态 + 最近同步（等宽数字）。
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final snap = state.snapshot;
    final online = snap?.online ?? false;

    return SoftCard(
      border: false,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '数据源',
                      style: AppText.caption1.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      state.sourceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.title2,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppGap.sm),
              StatusPill(
                label: state.loading ? '同步中' : (online ? '在线' : '离线'),
                color: online ? AppleColors.greenInk(context) : scheme.error,
                pulse: online && !state.loading,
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
              Icon(
                cupertino.CupertinoIcons.clock,
                size: 14,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                '最近同步',
                style: AppText.footnote.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Text(
                state.lastSync == null ? '尚未同步' : Fmt.clockSec(state.lastSync),
                style: AppText.number(theme.textTheme.titleMedium).copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tone = AppleColors.redInk(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: ShapeDecoration(
        color: tone.withValues(
          alpha: theme.brightness == Brightness.dark ? 0.18 : 0.10,
        ),
        shape: AppRadius.continuous(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            cupertino.CupertinoIcons.exclamationmark_triangle,
            size: 18,
            color: tone,
          ),
          const SizedBox(width: AppGap.sm),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 左标签 + 右值（可选尾部控件）。
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.trailing,
    this.mono = false,
  });

  final String label;
  final String value;
  final Widget? trailing;

  /// 域名 / ID / 时间这类值用等宽数字，扫读更快
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final valueStyle = mono
        ? AppText.number(theme.textTheme.bodySmall).copyWith(
            color: scheme.onSurface,
          )
        : theme.textTheme.bodySmall?.copyWith(color: scheme.onSurface);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppGap.page,
        vertical: 11,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: AppText.footnote.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: valueStyle,
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppGap.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppGap.page,
        vertical: 14,
      ),
      child: Text(
        text,
        style: AppText.footnote.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.clock,
    required this.title,
    required this.detail,
  });

  final String clock;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppGap.page,
        vertical: 9,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 46,
            child: Text(
              clock,
              style: AppText.number(theme.textTheme.labelSmall).copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodySmall),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    detail,
                    style: AppText.caption1.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 操作行：图标方块 + 文案 + 加载指示器 / 箭头。
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.tint,
    required this.label,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final Color tint;
  final String label;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ApplePressable(
      onTap: onTap,
      enforceMinTarget: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppGap.page,
          10,
          AppGap.page,
          10,
        ),
        child: Row(
          children: [
            Container(
              width: 29,
              height: 29,
              decoration: ShapeDecoration(
                color: tint,
                shape: AppRadius.continuous(7),
              ),
              child: Icon(icon, size: 17, color: Colors.white),
            ),
            const SizedBox(width: AppGap.md),
            Expanded(
              child: Text(label, style: theme.textTheme.bodyLarge),
            ),
            if (busy)
              const cupertino.CupertinoActivityIndicator(radius: 8)
            else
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
    );
  }
}

/// 开发者控制台风格代码块：等宽字体、深浅适配底、可选中、一键复制。
class _CodeBlock extends StatelessWidget {
  const _CodeBlock({
    required this.title,
    required this.code,
    required this.onCopy,
  });

  final String title;
  final String code;
  final VoidCallback onCopy;

  static const TextStyle _mono = TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: ['Menlo', 'Courier New', AppFont.sans],
    fontSize: 12,
    height: 1.55,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: ShapeDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : scheme.surfaceContainerLow,
        shape: AppRadius.continuous(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: [
                Icon(
                  cupertino.CupertinoIcons.chevron_left_slash_chevron_right,
                  size: 14,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: AppText.footnote.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ApplePressable(
                  onTap: onCopy,
                  haptic: false,
                  enforceMinTarget: false,
                  semanticsLabel: '复制代码',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          cupertino.CupertinoIcons.doc_on_doc,
                          size: 13,
                          color: AppleColors.blueInk(context),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '复制',
                          style: AppText.footnote.copyWith(
                            color: AppleColors.blueInk(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: AppGap.hairline,
            child: ColoredBox(color: scheme.outlineVariant),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: SelectableText(
              code,
              style: _mono.copyWith(
                color:
                    isDark ? const Color(0xFFE5E5EA) : const Color(0xFF1C1C1E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
