import 'package:material_ui/material_ui.dart';

import 'dev_defaults.dart';
import 'models/credentials.dart';
import 'pages/dashboard_page.dart';
import 'pages/settings_page.dart';
import 'services/credential_store.dart';

void main() {
  runApp(const PetFeederApp());
}

class PetFeederApp extends StatelessWidget {
  const PetFeederApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '宠物喂食器',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D6B)),
      ),
      home: const _RootGate(),
    );
  }
}

/// 启动时读取本机凭据：没有就先进设置页，有就直接进仪表盘。
class _RootGate extends StatefulWidget {
  const _RootGate();

  @override
  State<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<_RootGate> {
  final CredentialStore _store = CredentialStore();

  HwCredentials? _credentials;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    HwCredentials? credentials;
    try {
      credentials = await _store.load();
    } catch (_) {
      credentials = null;
    }
    // 本机没有保存过凭据时，用开发默认值兜底，省去每次手填
    credentials ??= DevDefaults.credentials;
    if (!mounted) return;
    setState(() {
      _credentials = credentials;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final credentials = _credentials;
    if (credentials == null || !credentials.isComplete) {
      return SettingsPage(
        store: _store,
        initial: credentials,
        onSaved: (saved) {
          setState(() => _credentials = saved);
        },
      );
    }

    return DashboardPage(
      key: ValueKey(credentials.deviceId),
      credentials: credentials,
      store: _store,
    );
  }
}
