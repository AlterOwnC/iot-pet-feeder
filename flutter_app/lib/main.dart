import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:material_ui/material_ui.dart';

import 'data/local_store.dart';
import 'models/credentials.dart';
import 'pages/shell_page.dart';
import 'services/credential_store.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PetFeederApp());
}

/// 应用根节点。
///
/// 启动数据（LocalStore → AppState）在这一层读取，因为 ThemeMode 必须在
/// MaterialApp 之上才能生效：`themeMode` 变了要重建整棵树。
class PetFeederApp extends StatefulWidget {
  const PetFeederApp({super.key});

  @override
  State<PetFeederApp> createState() => _PetFeederAppState();
}

class _PetFeederAppState extends State<PetFeederApp> {
  AppState? _state;
  String? _failure;

  /// 未读到偏好前先按浅色渲染，避免深色系统下启动闪一下深色再切回浅色。
  ThemeMode _themeMode = ThemeMode.light;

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

      if (!mounted) {
        state.dispose();
        return;
      }
      state.addListener(_syncThemeMode);
      setState(() {
        _state = state;
        _themeMode = state.themeMode;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _failure = '$e');
    }
  }

  /// AppState 每 20 秒 tick 一次，这里只在主题真的变了才 setState。
  void _syncThemeMode() {
    final state = _state;
    if (state == null) return;
    if (state.themeMode == _themeMode) return;
    setState(() => _themeMode = state.themeMode);
  }

  @override
  void dispose() {
    _state?.removeListener(_syncThemeMode);
    _state?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return MaterialApp(
      title: '宠物喂食机',
      debugShowCheckedModeBanner: false,
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: _themeMode,
      home: state == null
          ? _Splash(failure: _failure)
          : AppScope(notifier: state, child: const ShellPage()),
    );
  }
}

/// 主题只构建一次，切主题时复用同一份 ThemeData。
final ThemeData _lightTheme = AppTheme.light();
final ThemeData _darkTheme = AppTheme.dark();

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

/// 启动页：iOS 极简风——连续圆角图标 + 系统指示器，没有任何装饰。
class _Splash extends StatelessWidget {
  const _Splash({this.failure});

  final String? failure;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final failed = failure != null;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppGap.huge),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: ShapeDecoration(
                    shape: AppRadius.continuous(22),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        scheme.primary,
                        scheme.primary.withValues(alpha: 0.82),
                      ],
                    ),
                  ),
                  child: Icon(
                    Icons.pets_rounded,
                    size: 38,
                    color: scheme.onPrimary,
                  ),
                ),
                const SizedBox(height: AppGap.xl),
                Text(
                  '宠物喂食机',
                  style: theme.textTheme.displaySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppGap.xs),
                Text(
                  failed ? '启动遇到问题' : '正在连接设备',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppGap.xxl),
                if (!failed)
                  const cupertino.CupertinoActivityIndicator(radius: 9)
                else
                  Text(
                    failure!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
