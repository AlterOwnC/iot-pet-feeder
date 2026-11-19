import '../config.dart';

/// 设备影子快照。
///
/// 华为云影子结构：{"device_id": "...", "shadow": [{"service_id": "data",
///   "desired": {"properties": {...}, "event_time": "..."},
///   "reported": {"properties": {...}, "event_time": "..."}, "version": n}]}
class ShadowSnapshot {
  const ShadowSnapshot({
    this.humi,
    this.temp,
    this.bmp,
    this.fanDesired,
    this.fanReported,
    this.reportedAt,
    this.version = 0,
  });

  final double? humi;
  final double? temp;
  final double? bmp;

  /// 期望值（App 下发后平台会写在这里）
  final bool? fanDesired;

  /// 上报值（设备实际状态）
  final bool? fanReported;

  final DateTime? reportedAt;
  final int version;

  bool get hasSensorData => humi != null || temp != null || bmp != null;

  /// 风扇当前应显示的状态：优先期望值，其次上报值
  bool get fanState => fanDesired ?? fanReported ?? false;

  factory ShadowSnapshot.fromJson(Map<String, dynamic> json) {
    final rawShadow = json['shadow'];
    Map<String, dynamic>? entry;
    if (rawShadow is List) {
      for (final item in rawShadow) {
        if (item is Map && item['service_id'] == AppConfig.serviceId) {
          entry = Map<String, dynamic>.from(item);
          break;
        }
      }
      // 找不到指定 service_id 时，退化为第一条，避免整页空白
      if (entry == null && rawShadow.isNotEmpty && rawShadow.first is Map) {
        entry = Map<String, dynamic>.from(rawShadow.first as Map);
      }
    }
    if (entry == null) {
      return const ShadowSnapshot();
    }

    final reported = _properties(entry['reported']);
    final desired = _properties(entry['desired']);

    return ShadowSnapshot(
      humi: _toDouble(reported[AppConfig.propHumi]),
      temp: _toDouble(reported[AppConfig.propTemp]),
      bmp: _toDouble(reported[AppConfig.propBmp]),
      fanDesired: _toBool(desired[AppConfig.commandParamFan]),
      fanReported: _toBool(reported[AppConfig.commandParamFan]),
      reportedAt: _parseEventTime(entry['reported']),
      version: (entry['version'] is num) ? (entry['version'] as num).toInt() : 0,
    );
  }

  static Map<String, dynamic> _properties(dynamic section) {
    if (section is Map && section['properties'] is Map) {
      return Map<String, dynamic>.from(section['properties'] as Map);
    }
    return const {};
  }

  static DateTime? _parseEventTime(dynamic section) {
    if (section is Map) {
      final raw = section['event_time'];
      if (raw is String && raw.isNotEmpty) {
        // 形如 20230925T081357Z
        final normalized = raw.replaceFirst('T', '').replaceFirst('Z', '');
        if (normalized.length >= 14) {
          final y = normalized.substring(0, 4);
          final mo = normalized.substring(4, 6);
          final d = normalized.substring(6, 8);
          final h = normalized.substring(8, 10);
          final mi = normalized.substring(10, 12);
          final s = normalized.substring(12, 14);
          return DateTime.tryParse('$y-$mo-${d}T$h:$mi:${s}Z')?.toLocal();
        }
      }
    }
    return null;
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static bool? _toBool(dynamic value) {
    if (value == null) return null;
    if (value is bool) return value;
    final text = value.toString().toLowerCase();
    if (text == 'true' || text == '1' || text == 'on') return true;
    if (text == 'false' || text == '0' || text == 'off') return false;
    return null;
  }
}
