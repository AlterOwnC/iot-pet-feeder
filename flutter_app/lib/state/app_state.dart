import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/cloud_repository.dart';
import '../data/demo_repository.dart';
import '../data/local_store.dart';
import '../data/repository.dart';
import '../models/credentials.dart';
import '../models/device_snapshot.dart';
import '../models/feed_event.dart';
import '../models/feeding_plan.dart';
import '../models/sensor_sample.dart';
import '../services/api_exception.dart';

/// 下一次喂食的时间与来源
class UpcomingFeed {
  const UpcomingFeed({required this.plan, required this.time});

  final FeedingPlan plan;
  final DateTime time;

  Duration get remaining => time.difference(DateTime.now());
}

/// 全局状态。用 ChangeNotifier，不引第三方状态管理库。
class AppState extends ChangeNotifier {
  AppState({required this.store, this.credentials}) {
    _demoMode = store.demoMode;
    _dryAuto = store.dryAuto;
    _dryThreshold = store.dryThreshold;
    _plans = List.of(store.readPlans());
    _events = List.of(store.readEvents());
    _petName = store.petName;
    _petBreed = store.petBreed;
    _petWeight = store.petWeight;
    _petBirth = store.petBirth;
    _deviceName = store.deviceName;
    _themeMode = store.themeMode;
    _buildRepository();
  }

  final LocalStore store;
  HwCredentials? credentials;

  // ------------------------------------------------------------ 数据源

  late PetFeederRepository _repository;
  DemoRepository? _demo;
  bool _demoMode = true;

  bool get demoMode => _demoMode;
  bool get canUseCloud => credentials != null && credentials!.isComplete;
  String get sourceLabel => _repository.sourceLabel;
  bool get supportsFeeding => _repository.supportsFeeding;

  void _buildRepository() {
    final creds = credentials;
    if (_demoMode || creds == null || !creds.isComplete) {
      final demo = DemoRepository();
      _demo = demo;
      _repository = demo;
    } else {
      _demo = null;
      _repository = CloudRepository(credentials: creds);
    }
  }

  // ------------------------------------------------------------ 设备状态

  DeviceSnapshot? _snapshot;
  DeviceSnapshot? get snapshot => _snapshot;

  bool _loading = false;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  DateTime? _lastSync;
  DateTime? get lastSync => _lastSync;

  bool get isOnline => _snapshot?.online ?? false;

  // ------------------------------------------------------------ 列表与偏好

  late List<FeedingPlan> _plans;
  List<FeedingPlan> get plans {
    final sorted = List.of(_plans)
      ..sort((a, b) => a.minutesOfDay.compareTo(b.minutesOfDay));
    return List.unmodifiable(sorted);
  }

  late List<FeedEvent> _events;
  List<FeedEvent> get events => List.unmodifiable(_events);

  final List<SensorSample> _history = [];
  List<SensorSample> get history => List.unmodifiable(_history);

  bool _dryAuto = true;
  bool get dryAuto => _dryAuto;

  double _dryThreshold = 60;
  double get dryThreshold => _dryThreshold;

  late String _petName;
  String get petName => _petName;

  late String _petBreed;
  String get petBreed => _petBreed;

  late double _petWeight;
  double get petWeight => _petWeight;

  DateTime? _petBirth;
  DateTime? get petBirth => _petBirth;

  late String _deviceName;
  String get deviceName => _deviceName;

  // ------------------------------------------------------------ 外观

  /// 当前主题模式，默认浅色优先；由 LocalStore 持久化。
  ThemeMode _themeMode = ThemeMode.light;
  ThemeMode get themeMode => _themeMode;

  /// 切换深浅色。main.dart 监听本字段，变化时重建 MaterialApp。
  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    _notify();
    await store.setThemeMode(mode);
  }

  bool _feeding = false;
  bool get feeding => _feeding;

  String? _commandNote;
  String? get commandNote => _commandNote;

  Timer? _ticker;
  bool _disposed = false;

  // ------------------------------------------------------------ 生命周期

  Future<void> init() async {
    if (_demoMode) {
      _history
        ..clear()
        ..addAll(_demo?.seedHistory() ?? const []);
    }
    await refresh(silent: true);
    _startTicker();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    super.dispose();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 20), (_) => _tick());
  }

  /// 每 20 秒检查一次：定时计划是否到点、自动干燥是否需要动作。
  Future<void> _tick() async {
    await _runScheduledPlans();
  }

  // ------------------------------------------------------------ 刷新

  Future<void> refresh({bool silent = false}) async {
    if (_loading) return;
    _loading = true;
    if (!silent) _error = null;
    _notify();

    try {
      final snap = await _repository.fetchSnapshot();
      _snapshot = snap;
      _lastSync = DateTime.now();
      _error = null;
      if (snap.temp != null || snap.humi != null) {
        _history.add(
          SensorSample(
              time: snap.reportedAt ?? DateTime.now(),
              temp: snap.temp,
              humi: snap.humi),
        );
        if (_history.length > 288) {
          _history.removeRange(0, _history.length - 288);
        }
      }
      _notify();
      await _evaluateAutoDry(snap);
      await _checkReservoirWarnings(snap);
    } on ApiException catch (e) {
      _error = e.message;
    } on UnsupportedAction catch (e) {
      _error = e.message;
    } catch (e) {
      _error = '刷新失败：$e';
    } finally {
      _loading = false;
      _notify();
    }
  }

  // ------------------------------------------------------------ 自动干燥

  Future<void> _evaluateAutoDry(DeviceSnapshot snap) async {
    if (!_dryAuto || !snap.online) return;
    final humi = snap.humi;
    if (humi == null) return;

    // 超过阈值启动，低于阈值 5 个百分点停止，留出回差避免反复启停
    if (!snap.dryOn && humi > _dryThreshold) {
      await _applyDry(true, auto: true, humi: humi);
    } else if (snap.dryOn && humi < _dryThreshold - 5) {
      await _applyDry(false, auto: true, humi: humi);
    }
  }

  Future<void> _applyDry(
    bool on, {
    required bool auto,
    double? humi,
  }) async {
    try {
      await _repository.setDry(on);
      _snapshot = _snapshot?.copyWith(dryOn: on);
      _addEvent(
        FeedEvent(
          id: _newId(),
          time: DateTime.now(),
          kind: on ? EventKind.dryOn : EventKind.dryOff,
          detail: auto
              ? '湿度 ${humi?.toStringAsFixed(0) ?? '--'}%，自动${on ? '启动' : '停止'}'
              : '手动${on ? '启动' : '停止'}',
        ),
      );
      _notify();
    } catch (_) {
      // 自动动作失败不打扰用户，下一次 tick 会重试
    }
  }

  Future<void> setDry(bool on) async {
    try {
      await _repository.setDry(on);
      _snapshot = _snapshot?.copyWith(dryOn: on);
      _commandNote = on ? '已开启料仓干燥' : '已关闭料仓干燥';
      _addEvent(
        FeedEvent(
          id: _newId(),
          time: DateTime.now(),
          kind: on ? EventKind.dryOn : EventKind.dryOff,
          detail: '手动操作',
        ),
      );
      _notify();
    } on UnsupportedAction catch (e) {
      _commandNote = e.message;
      _notify();
      rethrow;
    } catch (e) {
      _commandNote = '操作失败：$e';
      _notify();
      rethrow;
    }
  }

  Future<void> setAutoDry(bool value) async {
    _dryAuto = value;
    await store.setDryAuto(value);
    _notify();
  }

  Future<void> setDryThreshold(double value) async {
    _dryThreshold = value;
    await store.setDryThreshold(value);
    _notify();
  }

  // ------------------------------------------------------------ 喂食

  Future<void> feed(int portions, {bool scheduled = false}) async {
    if (_feeding) return;
    if (!_repository.supportsFeeding) {
      _commandNote = '当前数据源不支持喂食';
      _notify();
      throw const UnsupportedAction(
        '云端产品模型尚未定义喂食命令，切换到演示模式可体验完整流程。',
      );
    }

    _feeding = true;
    _commandNote = '已下发，等待设备回执…';
    _notify();

    try {
      await _repository.feed(portions);
      _addEvent(
        FeedEvent(
          id: _newId(),
          time: DateTime.now(),
          kind: scheduled ? EventKind.feedScheduled : EventKind.feedManual,
          portions: portions,
          detail: scheduled ? '按计划自动执行' : 'App 手动下发',
        ),
      );
      _commandNote = '设备已回执，投喂完成';
      await refresh(silent: true);
    } on UnsupportedAction catch (e) {
      _commandNote = e.message;
      _notify();
      rethrow;
    } on ApiException catch (e) {
      _commandNote = e.message;
      _notify();
      rethrow;
    } catch (e) {
      _commandNote = '喂食失败：$e';
      _notify();
      rethrow;
    } finally {
      _feeding = false;
      _notify();
    }
  }

  // ------------------------------------------------------------ 定时计划

  Future<void> addPlan(FeedingPlan plan) async {
    _plans.add(plan);
    await store.writePlans(_plans);
    _notify();
  }

  Future<void> updatePlan(FeedingPlan plan) async {
    final index = _plans.indexWhere((p) => p.id == plan.id);
    if (index < 0) return;
    _plans[index] = plan;
    await store.writePlans(_plans);
    _notify();
  }

  Future<void> deletePlan(String id) async {
    _plans.removeWhere((p) => p.id == id);
    await store.writePlans(_plans);
    _notify();
  }

  Future<void> togglePlan(FeedingPlan plan, bool enabled) async {
    await updatePlan(plan.copyWith(enabled: enabled));
  }

  final Set<String> _firedKeys = {};

  Future<void> _runScheduledPlans() async {
    final now = DateTime.now();
    for (final plan in _plans) {
      if (!plan.enabled) continue;
      if (!plan.weekdays.contains(now.weekday)) continue;
      if (now.hour != plan.hour || now.minute != plan.minute) continue;

      final key =
          '${plan.id}-${now.year}${now.month}${now.day}-${plan.hour}${plan.minute}';
      if (_firedKeys.contains(key)) continue;
      _firedKeys.add(key);

      try {
        await feed(plan.portions, scheduled: true);
      } catch (_) {
        // 失败已写入 commandNote，不打断 tick
      }
    }
  }

  /// 下一次计划喂食的时间；没有启用的计划时返回 null。
  UpcomingFeed? get upcoming {
    final now = DateTime.now();
    UpcomingFeed? best;
    for (final plan in _plans) {
      if (!plan.enabled || plan.weekdays.isEmpty) continue;
      for (var offset = 0; offset < 8; offset++) {
        final day = now.add(Duration(days: offset));
        if (!plan.weekdays.contains(day.weekday)) continue;
        final candidate = DateTime(
          day.year,
          day.month,
          day.day,
          plan.hour,
          plan.minute,
        );
        if (!candidate.isAfter(now)) continue;
        if (best == null || candidate.isBefore(best.time)) {
          best = UpcomingFeed(plan: plan, time: candidate);
        }
        break;
      }
    }
    return best;
  }

  // ------------------------------------------------------------ 记录

  void _addEvent(FeedEvent event) {
    _events.insert(0, event);
    if (_events.length > 200) {
      _events.removeRange(200, _events.length);
    }
    store.writeEvents(_events);
  }

  Future<void> _checkReservoirWarnings(DeviceSnapshot snap) async {
    if (!snap.online) return;
    final now = DateTime.now();

    final bowl = snap.bowlRatio;
    if (snap.hasReservoir && bowl < 0.15) {
      if (_shouldWarn(EventKind.lowBowl, now)) {
        _addEvent(
          FeedEvent(
            id: _newId(),
            time: now,
            kind: EventKind.lowBowl,
            detail: '余粮 ${snap.bowlGram?.toStringAsFixed(0)} g，请及时补粮',
          ),
        );
      }
    }
    final water = snap.waterRatio;
    if (snap.hasWater && water < 0.20) {
      if (_shouldWarn(EventKind.lowWater, now)) {
        _addEvent(
          FeedEvent(
            id: _newId(),
            time: now,
            kind: EventKind.lowWater,
            detail: '水位 ${(water * 100).toStringAsFixed(0)}%，请加水',
          ),
        );
      }
    }
  }

  /// 同类告警一天只记一次，避免刷新时刷屏。
  bool _shouldWarn(EventKind kind, DateTime now) {
    return !_events.any(
      (e) =>
          e.kind == kind &&
          e.time.year == now.year &&
          e.time.month == now.month &&
          e.time.day == now.day,
    );
  }

  int get todayFeedCount {
    final now = DateTime.now();
    return _events
        .where((e) =>
            e.kind.isFeed &&
            e.time.year == now.year &&
            e.time.month == now.month &&
            e.time.day == now.day)
        .fold(0, (sum, e) => sum + 1);
  }

  int get todayPortionCount {
    final now = DateTime.now();
    return _events
        .where((e) =>
            e.kind.isFeed &&
            e.time.year == now.year &&
            e.time.month == now.month &&
            e.time.day == now.day)
        .fold(0, (sum, e) => sum + e.portions);
  }

  /// 近 7 天统计，供「我的」页概览卡使用
  ({int feeds, int grams, int alerts}) get weeklyStats {
    final since = DateTime.now().subtract(const Duration(days: 7));
    var feeds = 0;
    var grams = 0;
    var alerts = 0;
    for (final e in _events) {
      if (e.time.isBefore(since)) continue;
      if (e.kind.isFeed) {
        feeds += 1;
        grams += e.portions * 10;
      } else if (e.kind.isAlert) {
        alerts += 1;
      }
    }
    return (feeds: feeds, grams: grams, alerts: alerts);
  }

  // ------------------------------------------------------------ 数据源切换

  Future<void> setDemoMode(bool value) async {
    if (_demoMode == value) return;
    _demoMode = value;
    await store.setDemoMode(value);
    _buildRepository();
    _history.clear();
    if (value && _demo != null) {
      _history.addAll(_demo!.seedHistory());
    }
    _error = null;
    _commandNote = null;
    _notify();
    await refresh();
  }

  DemoScenario get scenario => _demo?.scenario ?? DemoScenario.normal;

  Future<void> setScenario(DemoScenario value) async {
    if (_demo == null) return;
    _demo!.scenario = value;
    _notify();
    await refresh();
  }

  // ------------------------------------------------------------ 宠物与设备

  Future<void> savePet({
    required String name,
    required String breed,
    required double weight,
    DateTime? birth,
  }) async {
    _petName = name;
    _petBreed = breed;
    _petWeight = weight;
    _petBirth = birth;
    await store.savePet(
      name: name,
      breed: breed,
      weight: weight,
      birth: birth,
    );
    _notify();
  }

  Future<void> setDeviceName(String value) async {
    _deviceName = value;
    await store.setDeviceName(value);
    _notify();
  }

  Future<void> updateCredentials(HwCredentials? value) async {
    credentials = value;
    _buildRepository();
    _notify();
    await refresh();
  }

  static String _newId() => DateTime.now().microsecondsSinceEpoch.toString();
}
