import '../models/device_snapshot.dart';

/// 数据源接口。演示数据与真实云端各实现一份，界面只认这个接口。
abstract class PetFeederRepository {
  /// 是否支持「喂食」动作
  bool get supportsFeeding;

  /// 是否提供料桶余量与水位
  bool get supportsReservoir;

  /// 数据源名称，显示在诊断页
  String get sourceLabel;

  Future<DeviceSnapshot> fetchSnapshot();

  /// 下发喂食。份数在云端产品模型未定义前会被忽略。
  Future<void> feed(int portions);

  /// 料仓干燥开关
  Future<void> setDry(bool on);
}

/// 能力不支持时抛出，界面据此显示"未接入"而不是报错弹窗。
class UnsupportedAction implements Exception {
  const UnsupportedAction(this.message);

  final String message;

  @override
  String toString() => message;
}
