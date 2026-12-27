import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/services.dart' as services;
import 'package:material_ui/material_ui.dart';

import '../models/credentials.dart';
import '../services/api_exception.dart';
import '../services/credential_store.dart';
import '../services/iam_auth.dart';
import '../services/iotda_api.dart';
import '../theme/tokens.dart';
import '../widgets/apple_ui.dart';

/// 接入设置：填写华为云凭据，加密保存在本机 Keystore。
///
/// 业务校验、Keystore 写入与 IoTDA 连通性测试与改造前完全一致，
/// 只重做版式：iOS InsetGrouped 表单 + 导航栏右侧保存 + 系统红清空。
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.store,
    this.initial,
    this.onSaved,
    this.onCleared,
  });

  final CredentialStore store;
  final HwCredentials? initial;
  final ValueChanged<HwCredentials>? onSaved;

  /// 清空本机凭据后的回调（可选，用于把上层状态切回演示模式）
  final VoidCallback? onCleared;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _domainCtrl;
  late final TextEditingController _userCtrl;
  late final TextEditingController _passwordCtrl;
  late final TextEditingController _projectCtrl;
  late final TextEditingController _deviceCtrl;
  late final TextEditingController _endpointCtrl;
  late final TextEditingController _instanceCtrl;
  late final TextEditingController _deviceHostCtrl;

  bool _obscure = true;
  bool _testing = false;
  bool _saving = false;
  bool _showAdvanced = false;
  bool _showHelp = false;

  @override
  void initState() {
    super.initState();
    final c = widget.initial;
    _domainCtrl = TextEditingController(text: c?.domainName ?? '');
    _userCtrl = TextEditingController(text: c?.userName ?? '');
    _passwordCtrl = TextEditingController(text: c?.password ?? '');
    _projectCtrl = TextEditingController(text: c?.projectId ?? '');
    _deviceCtrl = TextEditingController(text: c?.deviceId ?? '');
    _endpointCtrl = TextEditingController(text: c?.endpoint ?? '');
    _instanceCtrl = TextEditingController(text: c?.instanceId ?? '');
    _deviceHostCtrl = TextEditingController(text: c?.deviceHost ?? '');
  }

  @override
  void dispose() {
    _domainCtrl.dispose();
    _userCtrl.dispose();
    _passwordCtrl.dispose();
    _projectCtrl.dispose();
    _deviceCtrl.dispose();
    _endpointCtrl.dispose();
    _instanceCtrl.dispose();
    _deviceHostCtrl.dispose();
    super.dispose();
  }

  HwCredentials _collect() => HwCredentials(
        domainName: _domainCtrl.text.trim(),
        userName: _userCtrl.text.trim(),
        password: _passwordCtrl.text,
        projectId: _projectCtrl.text.trim(),
        deviceId: _deviceCtrl.text.trim(),
        endpoint: _endpointCtrl.text.trim(),
        instanceId: _instanceCtrl.text.trim(),
        deviceHost: _deviceHostCtrl.text.trim(),
      );

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) return '请填写$label';
    return null;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final credentials = _collect();
    try {
      await widget.store.save(credentials);
      if (!mounted) return;
      services.HapticFeedback.lightImpact();
      widget.onSaved?.call(credentials);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已保存到本机（加密存储）')),
      );
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(credentials);
      }
    } catch (e) {
      if (!mounted) return;
      _toast('保存失败：$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _test() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    services.HapticFeedback.selectionClick();
    setState(() => _testing = true);
    final input = _collect();
    try {
      final auth = IamAuth();
      final session = await auth.session(input, forceRefresh: true);

      final projectId = input.projectId.trim().isNotEmpty
          ? input.projectId.trim()
          : (session.projectId ?? '');
      if (projectId.isEmpty) {
        throw ApiException('鉴权成功，但响应中未返回项目 ID，请手动填写 project_id');
      }
      final credentials = input.copyWith(projectId: projectId);

      final host = IotdaApi.resolveHost(credentials);
      final instanceId = IotdaApi.resolveInstanceId(credentials);
      final snapshot = await IotdaApi().fetchShadow(credentials, session.token);

      if (!mounted) return;
      _showResult(
        '连接成功',
        '鉴权通过，设备影子读取正常。\n\n'
            '应用侧域名：$host\n'
            'Instance-Id：${instanceId ?? '（不发送）'}\n'
            '项目 ID：$projectId\n\n'
            '温度：${snapshot.temp ?? '无数据'}\n'
            '湿度：${snapshot.humi ?? '无数据'}\n'
            '气压：${snapshot.bmp ?? '无数据'}\n'
            '风扇（期望值）：${snapshot.fanDesired ?? '未设置'}',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      _showResult('连接失败', e.message);
    } catch (e) {
      if (!mounted) return;
      _showResult('连接失败', '$e');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _clearCredentials() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => cupertino.CupertinoAlertDialog(
        title: const Text('清空本机凭据？'),
        content: const Text(
          '账号名、IAM 用户名与密码会从本机 Keystore 中删除，App 将回到演示模式。'
          '此操作无法撤销。',
        ),
        actions: [
          cupertino.CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          cupertino.CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await widget.store.clear();
    if (!mounted) return;
    services.HapticFeedback.mediumImpact();
    _domainCtrl.clear();
    _userCtrl.clear();
    _passwordCtrl.clear();
    _projectCtrl.clear();
    _deviceCtrl.clear();
    _endpointCtrl.clear();
    _instanceCtrl.clear();
    _deviceHostCtrl.clear();
    widget.onCleared?.call();
    _toast('本机凭据已清空，已切回演示模式');
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _showResult(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => cupertino.CupertinoAlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Text(body, style: const TextStyle(height: 1.55)),
        ),
        actions: [
          cupertino.CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('好'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: Form(
        key: _formKey,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            cupertino.CupertinoSliverNavigationBar(
              largeTitle: const Text('接入设置'),
              border: null,
              trailing: _SaveButton(
                saving: _saving,
                onPressed: _saving ? null : _save,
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
                  // ---------------- 凭证 ----------------
                  AppleGroupedSection(
                    header: '华为云 IoTDA 凭证',
                    footer: '密码通过系统级加密存储（Android Keystore），不会以明文写入文件，'
                        '也不会上传到除华为云以外的任何服务器。',
                    margin: EdgeInsets.zero,
                    dividerInset: 100,
                    children: [
                      _FieldRow(
                        label: '账号名',
                        child: TextFormField(
                          controller: _domainCtrl,
                          textInputAction: TextInputAction.next,
                          style: theme.textTheme.bodyLarge,
                          decoration: _fieldDecoration('华为云账号名，不是手机号'),
                          validator: (v) => _required(v, '账号名'),
                        ),
                      ),
                      _FieldRow(
                        label: 'IAM 用户',
                        child: TextFormField(
                          controller: _userCtrl,
                          textInputAction: TextInputAction.next,
                          style: theme.textTheme.bodyLarge,
                          decoration: _fieldDecoration('IAM 用户名'),
                          validator: (v) => _required(v, 'IAM 用户名'),
                        ),
                      ),
                      _FieldRow(
                        label: 'IAM 密码',
                        child: Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _passwordCtrl,
                                obscureText: _obscure,
                                style: theme.textTheme.bodyLarge,
                                decoration: _fieldDecoration('登录密码'),
                                validator: (v) =>
                                    (v == null || v.isEmpty) ? '请填写密码' : null,
                              ),
                            ),
                            cupertino.CupertinoButton(
                              padding: EdgeInsets.zero,
                              onPressed: () {
                                services.HapticFeedback.selectionClick();
                                setState(() => _obscure = !_obscure);
                              },
                              child: Icon(
                                _obscure
                                    ? cupertino.CupertinoIcons.eye
                                    : cupertino.CupertinoIcons.eye_slash,
                                size: 20,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _HelpRow(
                        expanded: _showHelp,
                        onTap: () {
                          services.HapticFeedback.selectionClick();
                          setState(() => _showHelp = !_showHelp);
                        },
                      ),
                      if (_showHelp) const _HelpText(),
                    ],
                  ),

                  const SizedBox(height: AppGap.lg),

                  // ---------------- 设备 ----------------
                  AppleGroupedSection(
                    header: '设备信息',
                    footer: '设备接入域名在设备详情 → 接入信息里（MQTTS 那一行）。'
                        '填了它会自动推导应用侧域名与 Instance-Id。',
                    margin: EdgeInsets.zero,
                    dividerInset: 100,
                    children: [
                      _FieldRow(
                        label: '设备 ID',
                        child: TextFormField(
                          controller: _deviceCtrl,
                          textInputAction: TextInputAction.next,
                          style: theme.textTheme.bodyLarge,
                          decoration: _fieldDecoration('IoTDA 设备详情里的设备 ID'),
                          validator: (v) => _required(v, '设备 ID'),
                        ),
                      ),
                      _FieldRow(
                        label: '设备域名',
                        child: TextFormField(
                          controller: _deviceHostCtrl,
                          keyboardType: TextInputType.url,
                          style: theme.textTheme.bodyLarge,
                          decoration:
                              _fieldDecoration('xxxx.st1.iotda-device…'),
                        ),
                      ),
                      _AdvancedRow(
                        expanded: _showAdvanced,
                        onTap: () {
                          services.HapticFeedback.selectionClick();
                          setState(() => _showAdvanced = !_showAdvanced);
                        },
                      ),
                      if (_showAdvanced) ...[
                        _FieldRow(
                          label: '项目 ID',
                          child: TextFormField(
                            controller: _projectCtrl,
                            textInputAction: TextInputAction.next,
                            style: theme.textTheme.bodyLarge,
                            decoration: _fieldDecoration('留空则自动获取'),
                          ),
                        ),
                        _FieldRow(
                          label: '应用域名',
                          child: TextFormField(
                            controller: _endpointCtrl,
                            keyboardType: TextInputType.url,
                            style: theme.textTheme.bodyLarge,
                            decoration: _fieldDecoration('留空则用推导值'),
                          ),
                        ),
                        _FieldRow(
                          label: 'Instance',
                          child: TextFormField(
                            controller: _instanceCtrl,
                            style: theme.textTheme.bodyLarge,
                            decoration: _fieldDecoration('一般留空'),
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: AppGap.lg),

                  // ---------------- 操作 ----------------
                  AppleGroupedSection(
                    header: '操作',
                    footer: '「测试连接」会用当前输入做一次 IAM 鉴权 + 设备影子读取，'
                        '不会写入本机存储。',
                    margin: EdgeInsets.zero,
                    dividerInset: 57,
                    children: [
                      _ActionRow(
                        icon: cupertino.CupertinoIcons.wifi,
                        tint: AppleColors.blue(context),
                        label: '测试连接',
                        busy: _testing,
                        onTap: _testing ? null : _test,
                      ),
                      _ActionRow(
                        icon: cupertino.CupertinoIcons.trash,
                        tint: scheme.error,
                        label: '清空本机凭据',
                        destructive: true,
                        onTap: _clearCredentials,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(String hint) {
    return InputDecoration(
      isDense: true,
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      hintText: hint,
      errorMaxLines: 2,
    );
  }
}

/// 导航栏右侧的保存按钮，保存中换成系统指示器。
class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.saving, required this.onPressed});

  final bool saving;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return cupertino.CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      child: saving
          ? const cupertino.CupertinoActivityIndicator(radius: 8)
          : Text(
              '保存',
              style: AppText.body.copyWith(
                color: AppleColors.blueInk(context),
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppGap.page),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 13),
            child: SizedBox(
              width: 84,
              child: Text(label, style: theme.textTheme.bodyLarge),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// 「凭据去哪找」折叠行。
class _HelpRow extends StatelessWidget {
  const _HelpRow({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ApplePressable(
      onTap: onTap,
      enforceMinTarget: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppGap.page,
          12,
          AppGap.page,
          12,
        ),
        child: Row(
          children: [
            Icon(
              cupertino.CupertinoIcons.info_circle,
              size: 18,
              color: AppleColors.blue(context),
            ),
            const SizedBox(width: AppGap.sm),
            Expanded(
              child: Text(
                '凭据去哪找',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: AppleColors.blueInk(context),
                ),
              ),
            ),
            Icon(
              expanded
                  ? cupertino.CupertinoIcons.chevron_up
                  : cupertino.CupertinoIcons.chevron_down,
              size: 14,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _HelpText extends StatelessWidget {
  const _HelpText();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppGap.page,
        0,
        AppGap.page,
        AppGap.lg,
      ),
      child: Text(
        '必填\n'
        '· 账号名 / IAM 用户名：控制台右上角「我的凭证」→ API 凭证\n'
        '· 密码：你登录华为云的密码\n'
        '· 设备 ID：IoTDA → 所有设备 → 设备详情\n\n'
        '推荐填写\n'
        '· 设备接入域名：设备详情 → 接入信息（MQTTS 那一行）\n\n'
        '不用填\n'
        '· 项目 ID：App 会从鉴权响应自动获取',
        style: theme.textTheme.bodySmall?.copyWith(
          height: 1.7,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// 「高级选项」折叠行。
class _AdvancedRow extends StatelessWidget {
  const _AdvancedRow({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ApplePressable(
      onTap: onTap,
      enforceMinTarget: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppGap.page,
          12,
          AppGap.page,
          12,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text('高级选项', style: theme.textTheme.bodyLarge),
            ),
            Text(
              '一般留空',
              style: AppText.footnote.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              expanded
                  ? cupertino.CupertinoIcons.chevron_up
                  : cupertino.CupertinoIcons.chevron_down,
              size: 14,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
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
    this.destructive = false,
  });

  final IconData icon;
  final Color tint;
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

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
              child: Text(
                label,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: destructive ? scheme.error : scheme.onSurface,
                ),
              ),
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
