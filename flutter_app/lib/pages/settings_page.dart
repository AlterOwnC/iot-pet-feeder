import 'package:material_ui/material_ui.dart';

import '../models/credentials.dart';
import '../services/api_exception.dart';
import '../services/credential_store.dart';
import '../services/iam_auth.dart';
import '../services/iotda_api.dart';
import '../theme/tokens.dart';
import '../widgets/soft_card.dart';

/// 接入设置：填写华为云凭据，加密保存在本机 Keystore。
///
/// 业务逻辑与改造前保持一致，只重做版式：
/// 必填 / 推荐 / 高级 三段分组，底部固定操作栏。
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.store,
    this.initial,
    this.onSaved,
  });

  final CredentialStore store;
  final HwCredentials? initial;
  final ValueChanged<HwCredentials>? onSaved;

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

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showResult(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Text(body, style: const TextStyle(height: 1.6)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('知道了'),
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
      appBar: AppBar(title: const Text('接入设置')),
      body: SafeArea(
        bottom: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppGap.page,
              AppGap.md,
              AppGap.page,
              AppGap.xl,
            ),
            children: [
              // ---------------- 说明 ----------------
              SoftCard(
                onTap: () => setState(() => _showHelp = !_showHelp),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                color: scheme.secondaryContainer.withValues(alpha: 0.45),
                border: false,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.help_outline_rounded,
                          size: 18,
                          color: scheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: AppGap.sm),
                        Expanded(
                          child: Text(
                            '凭据去哪找',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        Icon(
                          _showHelp
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 20,
                          color: scheme.onSecondaryContainer,
                        ),
                      ],
                    ),
                    AnimatedCrossFade(
                      firstChild: const SizedBox(width: double.infinity),
                      secondChild: Padding(
                        padding: const EdgeInsets.only(top: AppGap.sm),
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
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                      crossFadeState: _showHelp
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      duration: AppMotion.base,
                      sizeCurve: AppMotion.ease,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppGap.xl),

              const SectionHeader(title: '必填'),
              SoftCard(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _domainCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: '账号名',
                        hintText: '华为云账号名，不是手机号',
                      ),
                      validator: (v) => _required(v, '账号名'),
                    ),
                    const SizedBox(height: AppGap.md),
                    TextFormField(
                      controller: _userCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'IAM 用户名'),
                      validator: (v) => _required(v, 'IAM 用户名'),
                    ),
                    const SizedBox(height: AppGap.md),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: 'IAM 密码',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            size: 20,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? '请填写密码' : null,
                    ),
                    const SizedBox(height: AppGap.md),
                    TextFormField(
                      controller: _deviceCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: '设备 ID'),
                      validator: (v) => _required(v, '设备 ID'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppGap.xl),
              const SectionHeader(title: '推荐填写'),
              SoftCard(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: TextFormField(
                  controller: _deviceHostCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: '设备接入域名',
                    hintText: 'xxxxxxxxxx.st1.iotda-device.cn-south-1...',
                    helperText: '设备详情 → 接入信息。填了会自动推导应用侧域名与 Instance-Id',
                    helperMaxLines: 3,
                  ),
                ),
              ),

              const SizedBox(height: AppGap.xl),
              InkWell(
                onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Text('高级选项', style: theme.textTheme.titleSmall),
                      const SizedBox(width: AppGap.xs),
                      Icon(
                        _showAdvanced
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      const Spacer(),
                      Text(
                        '一般留空',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedCrossFade(
                firstChild: const SizedBox(width: double.infinity),
                secondChild: Padding(
                  padding: const EdgeInsets.only(top: AppGap.sm),
                  child: SoftCard(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _projectCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: '项目 ID',
                            hintText: '留空则由 App 自动获取',
                          ),
                        ),
                        const SizedBox(height: AppGap.md),
                        TextFormField(
                          controller: _endpointCtrl,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: '应用侧域名',
                            hintText: 'xxx.st1.iotda-app.cn-south-1...',
                            helperText: '留空则用推导值',
                            helperMaxLines: 2,
                          ),
                        ),
                        const SizedBox(height: AppGap.md),
                        TextFormField(
                          controller: _instanceCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Instance-Id',
                            hintText: '一般留空',
                            helperText: '若报 403 / IOTDA.000021，请清空此项后重试',
                            helperMaxLines: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                crossFadeState: _showAdvanced
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: AppMotion.base,
                sizeCurve: AppMotion.ease,
              ),

              const SizedBox(height: AppGap.xl),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _testing ? null : _test,
                      icon: _testing
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.wifi_tethering_rounded, size: 18),
                      label: Text(_testing ? '测试中…' : '测试连接'),
                    ),
                  ),
                  const SizedBox(width: AppGap.md),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(_saving ? '保存中…' : '保存'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppGap.lg),
              Text(
                '密码通过系统级加密存储（Android Keystore），不会以明文写入文件，'
                '也不会上传到除华为云以外的任何服务器。',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
