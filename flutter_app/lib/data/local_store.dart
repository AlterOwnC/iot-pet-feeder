import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/feed_event.dart';
import '../models/feeding_plan.dart';

/// 本机持久化。只存非敏感数据：
/// 定时计划、喂食记录、宠物档案、界面偏好。
/// 华为云凭据仍然走 flutter_secure_storage，不经过这里。
class LocalStore {
  LocalStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<LocalStore> open() async {
    return LocalStore(await SharedPreferences.getInstance());
  }

  // ------------------------------------------------------------ 键名

  static const _kPlans = 'plans.v1';
  static const _kEvents = 'events.v1';
  static const _kDemoMode = 'demo_mode.v1';
  static const _kDryAuto = 'dry_auto.v1';
  static const _kDryThreshold = 'dry_threshold.v1';
  static const _kPetName = 'pet_name.v1';
  static const _kPetBreed = 'pet_breed.v1';
  static const _kPetWeight = 'pet_weight.v1';
  static const _kPetBirth = 'pet_birth.v1';
  static const _kDeviceName = 'device_name.v1';
  static const _kThemeMode = 'theme_mode.v1';

  // ------------------------------------------------------------ 外观

  /// 主题模式：light / dark / system。
  ///
  /// 默认浅色优先——喂食机的使用场景以白天客厅为主，
  /// 且浅色是 iOS 的第一印象，用户可在「我的」里改成跟随系统或深色。
  ThemeMode get themeMode {
    switch (_prefs.getString(_kThemeMode)) {
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
      case 'light':
      default:
        return ThemeMode.light;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _prefs.setString(_kThemeMode, value);
  }

  // ------------------------------------------------------------ 计划

  List<FeedingPlan> readPlans() =>
      FeedingPlan.decodeAll(_prefs.getString(_kPlans));

  Future<void> writePlans(List<FeedingPlan> plans) async {
    await _prefs.setString(_kPlans, FeedingPlan.encodeAll(plans));
  }

  // ------------------------------------------------------------ 记录

  List<FeedEvent> readEvents() =>
      FeedEvent.decodeAll(_prefs.getString(_kEvents));

  Future<void> writeEvents(List<FeedEvent> events) async {
    await _prefs.setString(_kEvents, FeedEvent.encodeAll(events));
  }

  // ------------------------------------------------------------ 偏好

  bool get demoMode => _prefs.getBool(_kDemoMode) ?? true;

  Future<void> setDemoMode(bool value) async {
    await _prefs.setBool(_kDemoMode, value);
  }

  bool get dryAuto => _prefs.getBool(_kDryAuto) ?? true;

  Future<void> setDryAuto(bool value) async {
    await _prefs.setBool(_kDryAuto, value);
  }

  double get dryThreshold => _prefs.getDouble(_kDryThreshold) ?? 60;

  Future<void> setDryThreshold(double value) async {
    await _prefs.setDouble(_kDryThreshold, value);
  }

  // ------------------------------------------------------------ 宠物

  String get petName => _prefs.getString(_kPetName) ?? '豆豆';

  String get petBreed => _prefs.getString(_kPetBreed) ?? '英短蓝白';

  double get petWeight => _prefs.getDouble(_kPetWeight) ?? 4.2;

  DateTime? get petBirth {
    final raw = _prefs.getString(_kPetBirth);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> savePet({
    required String name,
    required String breed,
    required double weight,
    DateTime? birth,
  }) async {
    await _prefs.setString(_kPetName, name);
    await _prefs.setString(_kPetBreed, breed);
    await _prefs.setDouble(_kPetWeight, weight);
    if (birth != null) {
      await _prefs.setString(_kPetBirth, birth.toIso8601String());
    }
  }

  // ------------------------------------------------------------ 设备

  String get deviceName => _prefs.getString(_kDeviceName) ?? '客厅喂食机';

  Future<void> setDeviceName(String value) async {
    await _prefs.setString(_kDeviceName, value);
  }
}
