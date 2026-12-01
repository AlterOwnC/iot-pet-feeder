/// 设备的一次快照，供界面渲染。
///
/// 字段分两类：
/// - 云端真实存在的：温度、湿度、气压、在线状态、干燥开关
/// - 云端产品模型尚未定义的：料桶余量、水位、喂食份数
///
/// 后者在真实模式下为 null，界面显示「未接入」而不是假数字。
class DeviceSnapshot {
  const DeviceSnapshot({
    required this.online,
    this.statusLabel = '未知',
    this.temp,
    this.humi,
    this.bmp,
    this.bowlGram,
    this.waterPercent,
    this.dryOn = false,
    this.reportedAt,
  });

  final bool online;
  final String statusLabel;
  final double? temp;
  final double? humi;
  final double? bmp;

  /// 料桶余量（克）。null 表示当前数据源没有这个能力。
  final double? bowlGram;

  /// 水位百分比 0..100。null 表示没有这个能力。
  final double? waterPercent;

  final bool dryOn;
  final DateTime? reportedAt;

  bool get hasReservoir => bowlGram != null;
  bool get hasWater => waterPercent != null;

  /// 料桶剩余比例 0..1
  double get bowlRatio {
    final gram = bowlGram;
    if (gram == null) return 0;
    return (gram / 2000).clamp(0.0, 1.0);
  }

  /// 水位比例 0..1
  double get waterRatio {
    final percent = waterPercent;
    if (percent == null) return 0;
    return (percent / 100).clamp(0.0, 1.0);
  }

  /// 剩余可喂份数
  int get remainingPortions {
    final gram = bowlGram;
    if (gram == null) return 0;
    return (gram / 10).floor();
  }

  DeviceSnapshot copyWith({
    bool? online,
    String? statusLabel,
    double? temp,
    double? humi,
    double? bmp,
    double? bowlGram,
    double? waterPercent,
    bool? dryOn,
    DateTime? reportedAt,
  }) {
    return DeviceSnapshot(
      online: online ?? this.online,
      statusLabel: statusLabel ?? this.statusLabel,
      temp: temp ?? this.temp,
      humi: humi ?? this.humi,
      bmp: bmp ?? this.bmp,
      bowlGram: bowlGram ?? this.bowlGram,
      waterPercent: waterPercent ?? this.waterPercent,
      dryOn: dryOn ?? this.dryOn,
      reportedAt: reportedAt ?? this.reportedAt,
    );
  }
}
