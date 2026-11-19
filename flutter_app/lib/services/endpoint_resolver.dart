/// 从设备接入域名推导应用侧域名与 Instance-Id。
///
/// 华为云独立实例（标准版/企业版）的域名是成对的：
///   设备侧 a7d8836066.st1.iotda-device.cn-south-1.myhuaweicloud.com
///   应用侧 a7d8836066.st1.iotda-app.cn-south-1.myhuaweicloud.com
/// 共享的基础版则是：
///   设备侧 iotda-device.cn-south-1.myhuaweicloud.com
///   应用侧 iotda.cn-south-1.myhuaweicloud.com
///
/// 因此只要拿到设备侧域名，就能安全推出应用侧域名；前缀即 Instance-Id。
class EndpointResolver {
  EndpointResolver._();

  /// 返回推导出的应用侧域名；无法推导返回 null。
  static String? deriveAppEndpoint(String? deviceHost) {
    final host = normalize(deviceHost);
    if (host.isEmpty || !host.contains('iotda-device.')) return null;

    // 基础版：iotda-device.xxx -> iotda.xxx
    if (host.startsWith('iotda-device.')) {
      return host.replaceFirst('iotda-device.', 'iotda.');
    }

    // 独立实例：xxx.st1.iotda-device.xxx -> xxx.st1.iotda-app.xxx
    return host.replaceFirst('iotda-device.', 'iotda-app.');
  }

  /// 返回推导出的 Instance-Id；基础版返回 null（不需要该请求头）。
  static String? deriveInstanceId(String? deviceHost) {
    final host = normalize(deviceHost);
    if (host.isEmpty) return null;
    final dot = host.indexOf('.');
    if (dot <= 0) return null;
    final first = host.substring(0, dot);
    if (first == 'iotda-device') return null;
    return first;
  }

  /// 去掉协议头、端口、路径与空白，统一小写。
  static String normalize(String? raw) {
    if (raw == null) return '';
    var value = raw.trim();
    if (value.isEmpty) return '';
    value = value.replaceFirst(RegExp(r'^[a-zA-Z]+://'), '');
    final slash = value.indexOf('/');
    if (slash >= 0) value = value.substring(0, slash);
    final colon = value.indexOf(':');
    if (colon >= 0) value = value.substring(0, colon);
    return value.toLowerCase();
  }
}
