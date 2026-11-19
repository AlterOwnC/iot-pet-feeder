import 'package:material_ui/material_ui.dart';

import '../models/credentials.dart';
import '../services/api_exception.dart';
import '../services/credential_store.dart';
import '../services/iam_auth.dart';
import '../services/iotda_api.dart';

/// 接入设置页：填写华为云凭据，加密保存在本机。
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
        Navigator.of(context).pop();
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

      // project_id：手填优先，否则用鉴权响应里的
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
        content: SingleChildScrollView(child: Text(body)),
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
    return Scaffold(
      appBar: AppBar(title: const Text('接入设置')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline, size: 18, color: theme.colorScheme.primary),
                          const SizedBox(width: 8),
                          Text('凭据去哪找', style: theme.textTheme.titleSmall),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '必填项\n'
                        '· 账号名 / IAM 用户名：控制台右上角「我的凭证」→ API 凭证\n'
                        '· 密码：你登录华为云的密码\n'
                        '· 设备 ID：IoTDA → 所有设备 → 设备详情\n\n'
                        '选填但建议填\n'
                        '· 设备接入域名：设备详情 → 接入信息（MQTTS 那行）\n\n'
                        '不用填\n'
                        '· 项目 ID：App 会从鉴权响应自动获取',
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.6),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _domainCtrl,
                decoration: const InputDecoration(
                  labelText: '账号名（domain name）',
                  hintText: '华为云账号名，不是手机号',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
                validator: (v) => _required(v, '账号名'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _userCtrl,
                decoration: const InputDecoration(
                  labelText: 'IAM 用户名',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
                validator: (v) => _required(v, 'IAM 用户名'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordCtrl,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'IAM 密码',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => (v == null || v.isEmpty) ? '请填写密码' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _projectCtrl,
                decoration: const InputDecoration(
                  labelText: '项目 ID（选填）',
                  hintText: '留空则由 App 自动获取',
                  helperText: 'App 会从鉴权响应里读取，通常不需要手填',
                  helperMaxLines: 2,
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _deviceCtrl,
                decoration: const InputDecoration(
                  labelText: '设备 ID（device_id）',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => _required(v, '设备 ID'),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _deviceHostCtrl,
                decoration: const InputDecoration(
                  labelText: '设备接入域名（选填，推荐填）',
                  hintText: 'a7d8836066.st1.iotda-device.cn-south-1.myhuaweicloud.com',
                  helperText: '设备详情 → 接入信息 里的域名。填了会自动推导应用侧域名和 Instance-Id',
                  helperMaxLines: 3,
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 20),
              Text(
                '高级选项（一般留空）：只有在自动推导失败时才需要手动指定。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _endpointCtrl,
                decoration: const InputDecoration(
                  labelText: '应用侧域名（选填）',
                  hintText: 'xxx.st1.iotda-app.cn-south-1.myhuaweicloud.com',
                  helperText: '留空则用推导值；再不行回落到标准版域名',
                  helperMaxLines: 2,
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _instanceCtrl,
                decoration: const InputDecoration(
                  labelText: 'Instance-Id（选填）',
                  hintText: '一般留空',
                  helperText: '若报 403 / IOTDA.000021，请清空此项后重试',
                  helperMaxLines: 2,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _testing ? null : _test,
                      icon: _testing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.wifi_tethering),
                      label: Text(_testing ? '测试中…' : '测试连接'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(_saving ? '保存中…' : '保存'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                '说明：密码通过系统级加密存储（Android Keystore），不会以明文写入文件，也不会上传到除华为云以外的任何服务器。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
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
