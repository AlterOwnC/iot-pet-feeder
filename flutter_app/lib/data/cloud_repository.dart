import '../models/credentials.dart';
import '../models/device_snapshot.dart';
import '../models/device_status.dart';
import '../models/shadow_snapshot.dart';
import '../services/api_exception.dart';
import '../services/iam_auth.dart';
import '../services/iotda_api.dart';
import 'repository.dart';

/// 真实云端数据源：包装现有的 IAM 鉴权与 IoTDA 接口。
///
/// 这里只做适配，不改动 services/ 下任何既有逻辑。
class CloudRepository implements PetFeederRepository {
  CloudRepository({required this.credentials});

  final HwCredentials credentials;

  final IamAuth _auth = IamAuth();
  final IotdaApi _api = IotdaApi();

  @override
  bool get supportsFeeding => false;

  @override
  bool get supportsReservoir => false;

  @override
  String get sourceLabel => '华为云 IoTDA · 设备 ${_shortId(credentials.deviceId)}';

  @override
  Future<DeviceSnapshot> fetchSnapshot() async {
    return _withSession((creds, token) async {
      final ShadowSnapshot shadow = await _api.fetchShadow(creds, token);

      DeviceStatus? status;
      try {
        status = await _api.fetchDeviceStatus(creds, token);
      } on ApiException {
        // 状态查询失败不影响数据展示
        status = null;
      }

      return DeviceSnapshot(
        online: status?.isOnline ?? true,
        statusLabel: status?.label ?? '未知',
        temp: shadow.temp,
        humi: shadow.humi,
        bmp: shadow.bmp,
        // 云端产品模型未定义余量与水位，显式留空
        bowlGram: null,
        waterPercent: null,
        dryOn: shadow.fanState,
        reportedAt: shadow.reportedAt,
      );
    });
  }

  @override
  Future<void> feed(int portions) async {
    throw const UnsupportedAction(
      '云端产品模型只定义了 CMD 的 FAN 参数，没有喂食份数参数。\n'
      '在控制台为 CMD 增加 n（份数）参数后，把 CloudRepository.feed 指向该参数即可启用。',
    );
  }

  @override
  Future<void> setDry(bool on) async {
    await _withSession(
      (creds, token) => _api.sendFanCommand(creds, token, on: on),
    );
  }

  /// 统一处理鉴权与 401 重试，与改造前的仪表盘保持一致的策略。
  Future<T> _withSession<T>(
    Future<T> Function(HwCredentials credentials, String token) action,
  ) async {
    var session = await _auth.session(credentials);
    try {
      return await action(_effective(session), session.token);
    } on ApiException catch (e) {
      if (!e.isUnauthorized) rethrow;
      _auth.invalidate();
      session = await _auth.session(credentials, forceRefresh: true);
      return await action(_effective(session), session.token);
    }
  }

  HwCredentials _effective(IamSession session) {
    if (credentials.projectId.trim().isNotEmpty) return credentials;
    final projectId = session.projectId;
    if (projectId == null || projectId.isEmpty) {
      throw ApiException(
        '未能从鉴权响应取到项目 ID，请在接入设置里手动填写 project_id',
      );
    }
    return credentials.copyWith(projectId: projectId);
  }

  static String _shortId(String id) {
    if (id.length <= 10) return id;
    return '${id.substring(0, 6)}…${id.substring(id.length - 4)}';
  }
}
