/// 设备在线状态。
///
/// 来源：GET /v5/iot/{project_id}/devices/{device_id}
/// status 取值：ONLINE / OFFLINE / ABNORMAL / INACTIVE
class DeviceStatus {
  const DeviceStatus({
    required this.status,
    this.lastOnline,
    this.lastActivity,
  });

  final String status;

  /// 连接状态最后一次变化的时间（近似"最后在线时间"）
  final DateTime? lastOnline;

  /// 设备最后一次活动时间
  final DateTime? lastActivity;

  bool get isOnline => status.toUpperCase() == 'ONLINE';

  String get label {
    switch (status.toUpperCase()) {
      case 'ONLINE':
        return '在线';
      case 'OFFLINE':
        return '离线';
      case 'ABNORMAL':
        return '异常';
      case 'INACTIVE':
        return '未激活';
      default:
        return status;
    }
  }

  factory DeviceStatus.fromJson(Map<String, dynamic> json) {
    return DeviceStatus(
      status: (json['status'] ?? 'UNKNOWN').toString(),
      lastOnline: _parse(json['connection_status_update_time']),
      lastActivity: _parse(json['active_time']),
    );
  }

  static DateTime? _parse(dynamic value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }
}
