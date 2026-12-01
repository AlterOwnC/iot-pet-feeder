import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../widgets/soft_card.dart';

/// 诊断：数据源、凭据摘要、最近事件。答辩时排查问题用得上。
class DiagnosticsPage extends StatelessWidget {
  const DiagnosticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final creds = state.credentials;

    return Scaffold(
      appBar: AppBar(
        title: const Text('诊断'),
        actions: [
          IconButton(
            onPressed: state.loading ? null : state.refresh,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: '重新同步',
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppGap.page,
            AppGap.md,
            AppGap.page,
            AppGap.huge,
          ),
          children: [
            SoftCard(
              padding: const EdgeInsets.all(AppGap.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('数据源', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppGap.md),
                  _Row(label: '当前来源', value: state.sourceLabel),
                  _Row(
                    label: '最后同步',
                    value: state.lastSync == null
                        ? '尚未同步'
                        : Fmt.clockSec(state.lastSync),
                  ),
                  _Row(
                    label: '设备状态',
                    value: state.snapshot?.statusLabel ?? '未知',
                  ),
                  _Row(
                    label: '支持喂食',
                    value: state.supportsFeeding ? '是' : '否（产品模型未定义）',
                  ),
                  if (state.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppGap.sm),
                      child: Text(
                        state.error!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.error,
                          height: 1.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppGap.md),
            SoftCard(
              padding: const EdgeInsets.all(AppGap.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('凭据摘要', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppGap.md),
                  if (creds == null)
                    Text(
                      '尚未填写华为云凭据，当前运行在演示模式。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.6,
                      ),
                    )
                  else ...[
                    _Row(label: '账号名', value: creds.domainName),
                    _Row(label: 'IAM 用户', value: creds.userName),
                    _Row(label: '设备 ID', value: creds.deviceId),
                    _Row(
                      label: '应用侧域名',
                      value: creds.endpoint.isEmpty ? '（自动推导）' : creds.endpoint,
                    ),
                    _Row(
                      label: 'Instance-Id',
                      value: creds.instanceId.isEmpty ? '（不发送）' : creds.instanceId,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppGap.md),
            SoftCard(
              padding: const EdgeInsets.all(AppGap.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('最近事件', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppGap.md),
                  if (state.events.isEmpty)
                    Text(
                      '暂无记录',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  else
                    for (final event in state.events.take(12))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '[${Fmt.clock(event.time)}] ${event.title}'
                          '${event.detail.isEmpty ? '' : ' · ${event.detail}'}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            height: 1.5,
                            color: scheme.onSurfaceVariant,
                          ),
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
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 86,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
