/// 华为云 IoTDA 接入配置。
///
/// 这里只放非敏感信息。账号密码等凭据由 App 内「设置」页输入，
/// 加密保存在本机（flutter_secure_storage），不会出现在代码里。
class AppConfig {
  AppConfig._();

  /// 区域：华南-广州
  static const String region = 'cn-south-1';

  /// IAM 鉴权域名，用于换取 X-Auth-Token
  static const String iamEndpoint = 'iam.$region.myhuaweicloud.com';

  /// IoTDA 应用侧域名（标准版/共享实例的默认值）。
  /// 独立实例（域名带 st1 前缀）需在设置页填写实例专属域名，代码会自动改用填写的值。
  static const String iotdaEndpoint = 'iotda.$region.myhuaweicloud.com';

  // ---------- 产品模型定义，必须与华为云控制台完全一致 ----------
  static const String serviceId = 'data';

  static const String propHumi = 'humi';
  static const String propTemp = 'temp';
  static const String propBmp = 'bmp';

  static const String commandName = 'CMD';
  static const String commandParamFan = 'FAN';

  // ---------- 展示单位，按实际产品模型调整 ----------
  static const String unitHumi = '%';
  static const String unitTemp = '℃';
  static const String unitBmp = 'hPa';

  static const Duration requestTimeout = Duration(seconds: 15);

  /// 命令下发专用超时：必须大于平台的同步命令等待时间（实测约 20s，
  /// 超时后平台返回 IOTDA.014111），否则客户端会先于平台放弃，
  /// 把"设备未回执"误报成"手机网络异常"。
  static const Duration commandTimeout = Duration(seconds: 35);

  /// Token 提前量：距离过期不足该时长时主动重新鉴权
  static const Duration tokenSafetyMargin = Duration(minutes: 10);
}
