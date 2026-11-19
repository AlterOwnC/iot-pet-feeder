import 'dart:convert';

/// 华为云接入凭据。全部由用户在 App 设置页填写，加密存储在本机。
class HwCredentials {
  const HwCredentials({
    required this.domainName,
    required this.userName,
    required this.password,
    this.projectId = '',
    required this.deviceId,
    this.endpoint = '',
    this.instanceId = '',
    this.deviceHost = '',
  });

  /// 华为云「账号名」（我的凭证 → API 凭证 页面顶部）
  final String domainName;

  /// IAM 用户名
  final String userName;

  /// IAM 用户密码
  final String password;

  /// 项目 ID（对应 cn-south-1）
  final String projectId;

  /// 设备 ID（IoTDA 控制台设备详情）
  final String deviceId;

  /// 应用侧域名。留空则用 AppConfig.iotdaEndpoint（标准版）。
  /// 独立实例需填类似 a7d8836066.st1.iotda-app.cn-south-1.myhuaweicloud.com
  final String endpoint;

  /// 独立实例 ID。留空则不发 Instance-Id 请求头（标准版不需要）。
  final String instanceId;

  /// 设备接入域名（设备详情里的「接入信息」）。
  /// 填了它就能自动推导应用侧域名与 Instance-Id，避免去控制台找。
  final String deviceHost;

  /// project_id 不再是必填项：留空时由鉴权响应自动解析。
  bool get isComplete => domainName.trim().isNotEmpty &&
      userName.trim().isNotEmpty &&
      password.isNotEmpty &&
      deviceId.trim().isNotEmpty;

  HwCredentials copyWith({
    String? domainName,
    String? userName,
    String? password,
    String? projectId,
    String? deviceId,
    String? endpoint,
    String? instanceId,
    String? deviceHost,
  }) {
    return HwCredentials(
      domainName: domainName ?? this.domainName,
      userName: userName ?? this.userName,
      password: password ?? this.password,
      projectId: projectId ?? this.projectId,
      deviceId: deviceId ?? this.deviceId,
      endpoint: endpoint ?? this.endpoint,
      instanceId: instanceId ?? this.instanceId,
      deviceHost: deviceHost ?? this.deviceHost,
    );
  }

  Map<String, dynamic> toJson() => {
        'domainName': domainName,
        'userName': userName,
        'password': password,
        'projectId': projectId,
        'deviceId': deviceId,
        'endpoint': endpoint,
        'instanceId': instanceId,
        'deviceHost': deviceHost,
      };

  factory HwCredentials.fromJson(Map<String, dynamic> json) {
    String read(String key) => (json[key] ?? '').toString();
    return HwCredentials(
      domainName: read('domainName'),
      userName: read('userName'),
      password: read('password'),
      projectId: read('projectId'),
      deviceId: read('deviceId'),
      endpoint: read('endpoint'),
      instanceId: read('instanceId'),
      deviceHost: read('deviceHost'),
    );
  }

  String encode() => jsonEncode(toJson());

  static HwCredentials? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return null;
      return HwCredentials.fromJson(map);
    } catch (_) {
      return null;
    }
  }
}
