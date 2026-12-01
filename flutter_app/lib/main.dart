import 'package:material_ui/material_ui.dart';

import 'data/local_store.dart';
import 'models/credentials.dart';
import 'pages/shell_page.dart';
import 'services/credential_store.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

void main() {
  runApp(const PetFeederApp());
}

class PetFeederApp extends StatelessWidget {
  const PetFeederApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '宠物喂食机',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const _Bootstrap(),
    );
  }
}

/// 启动时读取本机数据，完成后把状态注入整棵树。
class _Bootstrap extends StatefulWidget {
  const _Bootstrap();

  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  AppState? _state;
  String? _failure;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      final store = await LocalStore.open();

      HwCredentials? credentials;
      try {
        credentials = await CredentialStore().load();
      } catch (_) {
        credentials = null;
      }

      final state = AppState(store: store, credentials: credentials);
      await state.init();

      if (!mounted) return;
      setState(() => _state = state);
    } catch (e) {
      if (!mounted) return;
      setState(() => _failure = '$e');
    }
  }

  @override
  void dispose() {
    _state?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state != null) {
      return AppScope(notifier: state, child: const ShellPage());
    }
    return _Splash(failure: _failure);
  }
}

/// 把 AppState 挂到树上，子页面用 AppScope.of(context) 取。
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState super.notifier,
    required super.child,
  });

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope?.notifier != null, 'AppScope 未挂载');
    return scope!.notifier!;
  }

  /// 只读一次，不建立依赖，用于回调里调用方法。
  static AppState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope?.notifier != null, 'AppScope 未挂载');
    return scope!.notifier!;
  }
}

class _Splash extends StatelessWidget {
  const _Splash({this.failure});

  final String? failure;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                Icons.pets_rounded,
                size: 36,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: AppGap.lg),
            Text('宠物喂食机', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppGap.sm),
            if (failure == null)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: scheme.primary,
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppGap.huge),
                child: Text(
                  '启动失败：$failure',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
