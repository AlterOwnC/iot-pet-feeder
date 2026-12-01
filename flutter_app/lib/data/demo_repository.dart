import 'dart:math' as math;

import '../models/device_snapshot.dart';
import '../models/sensor_sample.dart';
import 'repository.dart';

/// 演示场景：一键切换设备状态，用于展示各种界面分支。
enum DemoScenario {
  normal('正常'),
  lowBowl('余粮不足'),
  lowWater('水位偏低'),
  offline('设备离线');

  const DemoScenario(this.label);

  final String label;
}

/// 演示数据源：全部状态在本地模拟，不联网。
///
/// 数值会随每次刷新轻微漂移，开启干燥后湿度逐步下降、关闭后缓慢回升，
/// 让"湿度超阈值 → 自动干燥 → 湿度回落"这条闭环在演示时真的跑得起来。
class DemoRepository implements PetFeederRepository {
  DemoRepository([this._scenario = DemoScenario.normal]);

  DemoScenario _scenario;

  final math.Random _random = math.Random(20261201);

  double _bowlGram = 1360;
  double _water = 45;
  double _temp = 26.4;
  double _humi = 58;
  double _bmp = 1008;
  bool _dryOn = false;
  DateTime _reportedAt = DateTime.now();

  DemoScenario get scenario => _scenario;

  set scenario(DemoScenario value) {
    _scenario = value;
    _applyScenario();
  }

  void _applyScenario() {
    switch (_scenario) {
      case DemoScenario.normal:
        _bowlGram = 1360;
        _water = 45;
        break;
      case DemoScenario.lowBowl:
        _bowlGram = 170;
        break;
      case DemoScenario.lowWater:
        _water = 12;
        break;
      case DemoScenario.offline:
        break;
    }
  }

  @override
  bool get supportsFeeding => true;

  @override
  bool get supportsReservoir => true;

  @override
  String get sourceLabel => '演示数据 · ${_scenario.label}';

  @override
  Future<DeviceSnapshot> fetchSnapshot() async {
    await Future<void>.delayed(const Duration(milliseconds: 320));

    if (_scenario == DemoScenario.offline) {
      return DeviceSnapshot(
        online: false,
        statusLabel: '离线',
        temp: _temp,
        humi: _humi,
        bmp: _bmp,
        bowlGram: _bowlGram,
        waterPercent: _water,
        dryOn: _dryOn,
        reportedAt: _reportedAt,
      );
    }

    // 温度在 26℃ 附近小幅游走
    _temp = (_temp + (_random.nextDouble() - 0.5) * 0.18).clamp(18.0, 34.0);
    _bmp = (_bmp + (_random.nextDouble() - 0.5) * 0.6).clamp(990.0, 1025.0);

    // 干燥开 → 湿度降；干燥关 → 湿度缓慢回升
    if (_dryOn) {
      _humi = (_humi - 0.9).clamp(35.0, 85.0);
    } else {
      _humi = (_humi + 0.25).clamp(35.0, 85.0);
    }

    _reportedAt = DateTime.now();

    return DeviceSnapshot(
      online: true,
      statusLabel: '在线',
      temp: _temp,
      humi: _humi,
      bmp: _bmp,
      bowlGram: _bowlGram,
      waterPercent: _water,
      dryOn: _dryOn,
      reportedAt: _reportedAt,
    );
  }

  @override
  Future<void> feed(int portions) async {
    if (_scenario == DemoScenario.offline) {
      throw const UnsupportedAction('设备离线，喂食命令无法送达');
    }
    await Future<void>.delayed(const Duration(milliseconds: 850));
    final gram = portions * 10.0;
    _bowlGram = math.max(0, _bowlGram - gram);
    _water = math.max(0, _water - portions * 1.2);
    _reportedAt = DateTime.now();
  }

  @override
  Future<void> setDry(bool on) async {
    if (_scenario == DemoScenario.offline) {
      throw const UnsupportedAction('设备离线，干燥命令无法送达');
    }
    await Future<void>.delayed(const Duration(milliseconds: 380));
    _dryOn = on;
  }

  /// 生成过去 24 小时的采样，让趋势图一进页面就有内容。
  List<SensorSample> seedHistory() {
    final now = DateTime.now();
    final samples = <SensorSample>[];
    for (var i = 23; i >= 0; i--) {
      final t = now.subtract(Duration(hours: i));
      // 白天温度高、夜间低，叠加一个小幅随机
      final dayWave = math.sin((t.hour - 6) / 24 * 2 * math.pi);
      final temp = 25.6 + dayWave * 1.8 + _random.nextDouble() * 0.5;
      final humi = 58 - dayWave * 6 + _random.nextDouble() * 2.4;
      samples.add(
        SensorSample(time: t, temp: temp, humi: humi.clamp(38, 78)),
      );
    }
    return samples;
  }
}
