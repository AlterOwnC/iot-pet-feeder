import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/credentials.dart';
import '../models/device_status.dart';
import '../models/shadow_snapshot.dart';
import 'api_exception.dart';
import 'endpoint_resolver.dart';

/// 华为云 IoTDA 应用侧接口封装（标准版 / 共享实例）。
class IotdaApi {
  IotdaApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// 查询设备影子：GET /v5/iot/{project_id}/devices/{device_id}/shadow
  Future<ShadowSnapshot> fetchShadow(
    HwCredentials credentials,
    String token,
  ) async {
    final uri = _uri(
      credentials,
      '/v5/iot/${_seg(credentials.projectId)}/devices/${_seg(credentials.deviceId)}/shadow',
    );

    final response = await _send(
      () => _client.get(uri, headers: _headers(credentials, token)),
      action: '查询设备影子',
    );

    final json = _decode(response, action: '查询设备影子');
    return ShadowSnapshot.fromJson(json);
  }

  /// 查询设备状态：GET /v5/iot/{project_id}/devices/{device_id}
  Future<DeviceStatus> fetchDeviceStatus(
    HwCredentials credentials,
    String token,
  ) async {
    final uri = _uri(
      credentials,
      '/v5/iot/${_seg(credentials.projectId)}/devices/${_seg(credentials.deviceId)}',
    );

    final response = await _send(
      () => _client.get(uri, headers: _headers(credentials, token)),
      action: '查询设备状态',
    );

    return DeviceStatus.fromJson(_decode(response, action: '查询设备状态'));
  }

  /// 下发命令：POST /v5/iot/{project_id}/devices/{device_id}/commands
  Future<CommandResult> sendFanCommand(
    HwCredentials credentials,
    String token, {
    required bool on,
  }) async {
    final uri = _uri(
      credentials,
      '/v5/iot/${_seg(credentials.projectId)}/devices/${_seg(credentials.deviceId)}/commands',
    );

    final payload = {
      'service_id': AppConfig.serviceId,
      'command_name': AppConfig.commandName,
      'paras': {AppConfig.commandParamFan: on},
    };

    final response = await _send(
      () => _client.post(
        uri,
        headers: _headers(credentials, token),
        body: jsonEncode(payload),
      ),
      action: '下发命令',
      timeout: AppConfig.commandTimeout,
    );

    final json = _decode(response, action: '下发命令');
    final commandId = json['command_id']?.toString() ?? '';
    if (commandId.isEmpty) {
      throw ApiException('命令已提交但未返回 command_id');
    }
    return CommandResult(commandId: commandId, raw: json);
  }

  /// 应用侧域名：手填优先 → 由设备域名推导 → 标准版默认值。
  Uri _uri(HwCredentials credentials, String path) {
    return Uri.https(resolveHost(credentials), path);
  }

  /// 独立实例必须带 Instance-Id；基础版为 null，不发该头。
  Map<String, String> _headers(HwCredentials credentials, String token) {
    final headers = <String, String>{
      'X-Auth-Token': token,
      'Content-Type': 'application/json; charset=utf-8',
    };
    final instanceId = resolveInstanceId(credentials);
    if (instanceId != null && instanceId.isNotEmpty) {
      headers['Instance-Id'] = instanceId;
    }
    return headers;
  }

  /// 应用侧域名：手填优先 → 由设备域名推导 → 报错提示。
  ///
  /// 不再回落到 `iotda.<region>.myhuaweicloud.com`：该域名在 cn-south-1
  /// 并不存在（DNS 无记录），回落只会产生误导性的 SocketException。
  static String resolveHost(HwCredentials credentials) {
    final manual = credentials.endpoint.trim();
    if (manual.isNotEmpty) return EndpointResolver.normalize(manual);
    final derived = EndpointResolver.deriveAppEndpoint(credentials.deviceHost);
    if (derived != null && derived.isNotEmpty) return derived;
    throw ApiException('未配置应用侧域名：请在设置页填写「设备接入域名」或「应用侧域名」后重试');
  }

  /// Instance-Id 只在用户显式填写时才发送。
  ///
  /// 曾经按域名前缀自动推导并发送，实测会返回
  /// 403 IOTDA.000021（User not found by IAM token...），
  /// 去掉该头后接口立即 200。因此不再推导，交由用户决定。
  static String? resolveInstanceId(HwCredentials credentials) {
    final manual = credentials.instanceId.trim();
    return manual.isEmpty ? null : manual;
  }

  String _seg(String value) => Uri.encodeComponent(value);

  Future<http.Response> _send(
    Future<http.Response> Function() request, {
    required String action,
    Duration? timeout,
  }) async {
    late http.Response response;
    try {
      response = await request().timeout(timeout ?? AppConfig.requestTimeout);
    } on TimeoutException {
      throw ApiException('$action超时，请检查手机网络或稍后重试');
    } catch (e) {
      throw ApiException('$action失败：$e');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        _extractError(response, action: action),
        statusCode: response.statusCode,
        errorCode: _extractCode(response),
      );
    }

    // 注意：华为云会把部分业务错误放在 HTTP 200 的响应体里，
    // 例如同步命令未收到设备回执时的 IOTDA.014111。必须显式检查，
    // 否则会被当成成功。
    final bodyError = _extractCode(response);
    if (bodyError != null) {
      throw ApiException(
        _extractError(response, action: action),
        statusCode: response.statusCode,
        errorCode: bodyError,
      );
    }
    return response;
  }

  Map<String, dynamic> _decode(http.Response response, {required String action}) {
    if (response.bodyBytes.isEmpty) return const {};
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is Map<String, dynamic>) return json;
      throw ApiException('$action返回格式异常');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('$action返回内容无法解析：$e');
    }
  }

  String _extractError(http.Response response, {required String action}) {
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is Map) {
        final msg = json['error_msg'] ?? json['message'] ?? json['error'];
        final code = json['error_code'];
        if (msg != null) {
          return code == null ? '$msg' : '$msg（$code）';
        }
      }
    } catch (_) {
      // 忽略
    }
    return '$action失败（HTTP ${response.statusCode}）';
  }

  String? _extractCode(http.Response response) {
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is Map) return json['error_code']?.toString();
    } catch (_) {
      // 忽略
    }
    return null;
  }
}
