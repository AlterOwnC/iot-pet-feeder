import 'models/credentials.dart';

/// 华为云 IoTDA 的默认凭据（模板）。
///
/// 仓库里只保留占位符：真实账号与密码由使用者在 App 的「接入设置」页输入一次，
/// 加密保存在系统 Keystore（flutter_secure_storage）里，不会落在代码中。
///
/// 想在本地省掉手填，可以把下面的占位符换成自己的值，但提交时注意不要带上。
class DevDefaults {
  DevDefaults._();

  static const String _domainName = 'YOUR_IAM_DOMAIN_NAME';
  static const String _userName = 'YOUR_IAM_USER_NAME';

  /// 密码不预置：由使用者在设置页粘贴一次，保存后进 Keystore。
  /// 密码为空不代表整组默认值作废，其余字段仍会预填（见下方 credentials 逻辑）。
  static const String _password = '';

  static const String _deviceId = 'YOUR_DEVICE_ID';

  /// 设备侧接入域名，用于推导应用侧域名
  static const String _deviceHost =
      'YOUR_INSTANCE.st1.iotda-device.cn-south-1.myhuaweicloud.com';

  /// 应用侧域名直接写死，避免推导或回落导致连错域名。
  static const String _endpoint =
      'YOUR_INSTANCE.st1.iotda-app.cn-south-1.myhuaweicloud.com';

  /// 独立实例 ID，请求头 Instance-Id 的值。
  /// 共享实例无需填写；实测发送该头会返回 403 IOTDA.000021，故默认留空。
  static const String _instanceId = '';

  /// 只要身份信息齐全就返回默认值。
  /// 不能因为密码为空就整组返回 null —— 那样账号名、设备 ID、域名都会丢，
  /// 用户只能从空白表单重新手填。
  ///
  /// 占位符未替换时同样返回 null，让 App 引导用户进入「接入设置」。
  static HwCredentials? get credentials {
    const credentials = HwCredentials(
      domainName: _domainName,
      userName: _userName,
      password: _password,
      deviceId: _deviceId,
      deviceHost: _deviceHost,
      endpoint: _endpoint,
      instanceId: _instanceId,
    );
    final hasIdentity = credentials.domainName.isNotEmpty &&
        credentials.userName.isNotEmpty &&
        credentials.deviceId.isNotEmpty;
    if (!hasIdentity) {
      return null;
    }
    if (credentials.domainName.startsWith('YOUR_') ||
        credentials.deviceId.startsWith('YOUR_')) {
      return null;
    }
    return credentials;
  }
}
