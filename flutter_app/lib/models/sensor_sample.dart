/// 一次温湿度采样，用于趋势图。
class SensorSample {
  const SensorSample({
    required this.time,
    this.temp,
    this.humi,
  });

  final DateTime time;
  final double? temp;
  final double? humi;
}
