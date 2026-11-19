import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../models/credentials.dart';
import '../models/device_status.dart';
import '../models/shadow_snapshot.dart';
import '../services/api_exception.dart';
import '../services/credential_store.dart';
import '../services/iam_auth.dart';
import '../services/iotda_api.dart';
import 'settings_page.dart';

/// 仪表盘：展示影子数据 + 下发风扇命令。
class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.credentials,
    required this.store,
  });

  final HwCredentials credentials;
  final CredentialStore store;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final IamAuth _auth = IamAuth();
  final IotdaApi _api = IotdaApi();

  ShadowSnapshot? _snapshot;
  DeviceStatus? _deviceStatus;
  DateTime? _lastSuccess;
  String? _error;
  bool _busy = false;
  bool _fanOn = false;
  bool _commanding = false;

  /// 开关下方的一行状态说明（已发送 / 已回执 / 未回执）
  String? _commandNote;
  final List<_LogEntry> _logs = [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// 统一处理鉴权与 401 重试：拿到会话后补齐 project_id 再发业务请求。
  Future<T> _withCredentials<T>(
    Future<T> Function(HwCredentials credentials, String token) action,
  ) async {
    var session = await _auth.session(widget.credentials);
    try {
      return await action(_effective(session), session.token);
    } on ApiException catch (e) {
      if (!e.isUnauthorized) rethrow;
      _auth.invalidate();
      session = await _auth.session(widget.credentials, forceRefresh: true);
      return await action(_effective(session), session.token);
    }
  }

  /// project_id 未填时，用鉴权响应里返回的项目 ID 补齐。
  HwCredentials _effective(IamSession session) {
    final current = widget.credentials;
    if (current.projectId.trim().isNotEmpty) return current;
    final projectId = session.projectId;
    if (projectId == null || projectId.isEmpty) {
      throw ApiException('未能从鉴权响应取到项目 ID，请在设置页手动填写 project_id');
    }
    return current.copyWith(projectId: projectId);
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _withCredentials((credentials, token) async {
        final snapshot = await _api.fetchShadow(credentials, token);
        DeviceStatus? status;
        try {
          status = await _api.fetchDeviceStatus(credentials, token);
        } on ApiException {
          // 状态查询失败不影响数据展示，只是不知道在线与否
          status = null;
        }
        return (snapshot, status);
      });
      final (snapshot, status) = result;
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _deviceStatus = status;
        _lastSuccess = DateTime.now();
        // 注意：FAN 是命令参数而非产品属性，影子不会回显它，
        // 因此 _fanOn 只维护本地最近一次下发意图，不被影子覆盖。
        _error = null;
      });
      _log('影子刷新成功，版本 v${snapshot.version}${status == null ? '' : '，设备${status.label}'}');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      _log('刷新失败：${e.message}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
      _log('刷新异常：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleFan(bool value) async {
    if (_commanding) return;
    final status = _deviceStatus;
    if (status != null && !status.isOnline) {
      _toast('设备当前离线，命令无法送达。请让设备上电联网后再试。');
      return;
    }
    final previous = _fanOn;
    // 乐观更新：先按用户意图切换，再等平台回执
    setState(() {
      _fanOn = value;
      _commanding = true;
      _commandNote = '已发送，等待设备回执（最长约 20 秒）…';
    });
    _log('下发命令 CMD：${AppConfig.commandParamFan}=$value');
    try {
      final result = await _withCredentials(
        (credentials, token) => _api.sendFanCommand(credentials, token, on: value),
      );
      if (!mounted) return;
      final shortId = result.commandId.length > 12
          ? '${result.commandId.substring(0, 12)}…'
          : result.commandId;
      setState(() => _commandNote = '设备已回执');
      _toast('下发成功，command_id: $shortId');
      _log('命令下发成功：${result.commandId}');
    } on ApiException catch (e) {
      if (!mounted) return;
      // IOTDA.014111：平台把命令送给设备了，但设备没回 commands/response。
      // 这种情况下设备很可能已经执行，不能回滚开关，只提示未回执。
      if (e.errorCode == 'IOTDA.014111') {
        setState(() => _commandNote = '命令已送达，设备未回执');
        _toast('命令已发出，但设备未回执（需设备端实现 commands/response）');
        _log('命令已下发，设备未回执（IOTDA.014111）');
        return;
      }
      setState(() {
        _fanOn = previous;
        _commandNote = null;
      });
      final friendly = _friendlyCommandError(e.message);
      _toast('下发失败：$friendly');
      _log('命令下发失败：$friendly');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fanOn = previous;
        _commandNote = null;
      });
      _toast('下发失败：$e');
      _log('命令下发失败：$e');
    } finally {
      if (mounted) setState(() => _commanding = false);
    }
  }

  /// 把平台的原始报错翻译成用户能看懂的话
  String _friendlyCommandError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('offline')) {
      return '设备离线，命令未送达。这是平台限制：同步命令要求设备在线。';
    }
    return raw;
  }

  void _log(String message) {
    if (!mounted) return;
    setState(() {
      _logs.insert(0, _LogEntry(DateTime.now(), message));
      if (_logs.length > 30) _logs.removeRange(30, _logs.length);
    });
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openSettings() async {
    final updated = await Navigator.of(context).push<HwCredentials>(
      MaterialPageRoute(
        builder: (_) => SettingsPage(store: widget.store, initial: widget.credentials),
      ),
    );
    if (updated != null) {
      _auth.invalidate();
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOnline = _deviceStatus?.isOnline ?? true;
    return Scaffold(
      appBar: AppBar(
        title: const Text('宠物喂食器'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _busy ? null : _refresh,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: '接入设置',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              _StatusBanner(
                error: _error,
                hasData: _snapshot?.hasSensorData ?? false,
                lastSuccess: _lastSuccess,
                status: _deviceStatus,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.thermostat,
                      label: '温度',
                      value: _format(_snapshot?.temp),
                      unit: AppConfig.unitTemp,
                      color: Colors.deepOrange,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.water_drop_outlined,
                      label: '湿度',
                      value: _format(_snapshot?.humi),
                      unit: AppConfig.unitHumi,
                      color: Colors.blue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.speed,
                      label: '气压',
                      value: _format(_snapshot?.bmp),
                      unit: AppConfig.unitBmp,
                      color: Colors.teal,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.history,
                      label: '设备上报时间',
                      value: _formatTime(_snapshot?.reportedAt),
                      unit: '',
                      color: theme.colorScheme.primary,
                      compact: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                child: SwitchListTile(
                  secondary: Icon(
                    _fanOn ? Icons.ac_unit : Icons.air,
                    color: _fanOn ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
                  ),
                  title: const Text('风扇'),
                  subtitle: Text(
                    _commanding
                        ? (_commandNote ?? '命令下发中…')
                        : (!isOnline
                            ? '设备离线，命令无法送达（同步命令要求设备在线）'
                            : (_commandNote ??
                                '下发 ${AppConfig.commandName} 命令，参数 ${AppConfig.commandParamFan}')),
                    style: theme.textTheme.bodySmall,
                  ),
                  value: _fanOn,
                  onChanged: (_commanding || !isOnline) ? null : _toggleFan,
                ),
              ),
              const SizedBox(height: 16),
              _LogPanel(logs: _logs),
            ],
          ),
        ),
      ),
    );
  }

  String _format(double? value) {
    if (value == null) return '--';
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  String _formatTime(DateTime? time) {
    if (time == null) return '--';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(time.month)}-${two(time.day)} ${two(time.hour)}:${two(time.minute)}';
  }
}

class _LogEntry {
  _LogEntry(this.time, this.message);
  final DateTime time;
  final String message;
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.error,
    required this.hasData,
    required this.lastSuccess,
    this.status,
  });

  final String? error;
  final bool hasData;
  final DateTime? lastSuccess;
  final DeviceStatus? status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (error == null) {
      final text = lastSuccess == null
          ? '尚未刷新'
          : '数据已同步 · ${_time(lastSuccess!)}';
      return Row(
        children: [
          Icon(Icons.cloud_done_outlined, size: 16, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: theme.textTheme.bodySmall),
          ),
          if (status != null) _DeviceChip(status: status!),
        ],
      );
    }

    final stale = hasData;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.cloud_off_outlined, size: 18, color: theme.colorScheme.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  stale ? '刷新失败，下方为上次成功数据（可能已过期）\n$error' : '刷新失败\n$error',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          if (status != null) ...[
            const SizedBox(height: 8),
            _DeviceChip(status: status!),
          ],
        ],
      ),
    );
  }

  String _time(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }
}

/// 设备在线状态徽标
class _DeviceChip extends StatelessWidget {
  const _DeviceChip({required this.status});

  final DeviceStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final online = status.isOnline;
    final color = online ? const Color(0xFF2E7D32) : theme.colorScheme.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(online ? Icons.circle : Icons.circle_outlined, size: 9, color: color),
          const SizedBox(width: 4),
          Text(
            '设备${status.label}',
            style: theme.textTheme.labelSmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: SizedBox(
          height: 96,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (compact ? theme.textTheme.titleMedium : theme.textTheme.headlineSmall)
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (unit.isNotEmpty) ...[
                    const SizedBox(width: 2),
                    Text(unit, style: theme.textTheme.bodySmall),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogPanel extends StatelessWidget {
  const _LogPanel({required this.logs});

  final List<_LogEntry> logs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.receipt_long_outlined, size: 16, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Text('请求日志', style: theme.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 8),
            if (logs.isEmpty)
              Text('暂无记录', style: theme.textTheme.bodySmall)
            else
              ...logs.take(8).map((entry) {
                String two(int v) => v.toString().padLeft(2, '0');
                final t = entry.time;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '[${two(t.hour)}:${two(t.minute)}:${two(t.second)}] ${entry.message}',
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
