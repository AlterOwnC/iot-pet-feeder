import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/credentials.dart';
import 'api_exception.dart';

/// 一次鉴权的结果：Token + 该 Token 绑定区域的 project_id。
///
/// project_id 由华为云在鉴权响应里直接返回（token.project.id），
/// 因此用户无需去控制台手动查询。
class IamSession {
  const IamSession({required this.token, this.projectId});

  final String token;
  final String? projectId;
}

/// 用 IAM 用户名/密码换取 X-Auth-Token，并在内存中缓存到接近过期。
class IamAuth {
  IamAuth({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  IamSession? _session;
  DateTime? _expiresAt;

  Future<IamSession> session(
    HwCredentials credentials, {
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _session != null &&
        _expiresAt != null &&
        _expiresAt!.isAfter(now.add(AppConfig.tokenSafetyMargin))) {
      return _session!;
    }

    final uri = Uri.https(AppConfig.iamEndpoint, '/v3/auth/tokens');
    final payload = {
      'auth': {
        'identity': {
          'methods': ['password'],
          'password': {
            'user': {
              'name': credentials.userName,
              'password': credentials.password,
              'domain': {'name': credentials.domainName},
            },
          },
        },
        // 指定区域后，响应里会带上 token.project.id，可直接当 project_id 用
        'scope': {
          'project': {'name': AppConfig.region},
        },
      },
    };

    late http.Response response;
    try {
      response = await _client
          .post(
            uri,
            // 注意：charset 必须写成 utf-8，http 包只认带连字符的写法，
            // 写成 utf8 会抛 FormatException: Unsupported encoding "utf8"
            headers: {'Content-Type': 'application/json; charset=utf-8'},
            body: jsonEncode(payload),
          )
          .timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw ApiException('连接 IAM 超时，请检查手机网络');
    } catch (e) {
      throw ApiException('无法连接 IAM：$e');
    }

    if (response.statusCode != 201) {
      throw ApiException(
        _extractError(response, fallback: '鉴权失败'),
        statusCode: response.statusCode,
      );
    }

    final token = response.headers['x-subject-token'];
    if (token == null || token.isEmpty) {
      throw ApiException('鉴权返回 201 但缺少 X-Subject-Token');
    }

    final body = _decodeBody(response.bodyBytes);
    _session = IamSession(token: token, projectId: _readProjectId(body));
    _expiresAt = _readExpiry(body) ?? DateTime.now().add(const Duration(hours: 12));
    return _session!;
  }

  void invalidate() {
    _session = null;
    _expiresAt = null;
  }

  Map<String, dynamic>? _decodeBody(List<int> bytes) {
    try {
      final json = jsonDecode(utf8.decode(bytes));
      return json is Map<String, dynamic> ? json : null;
    } catch (_) {
      return null;
    }
  }

  String? _readProjectId(Map<String, dynamic>? body) {
    final token = body?['token'];
    if (token is Map) {
      final project = token['project'];
      if (project is Map) {
        final id = project['id']?.toString();
        if (id != null && id.isNotEmpty) return id;
      }
    }
    return null;
  }

  DateTime? _readExpiry(Map<String, dynamic>? body) {
    final token = body?['token'];
    if (token is Map) {
      final expiresAt = token['expires_at'];
      if (expiresAt is String) {
        return DateTime.tryParse(expiresAt)?.toLocal();
      }
    }
    return null;
  }

  String _extractError(http.Response response, {required String fallback}) {
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is Map) {
        final error = json['error'];
        if (error is Map && error['message'] != null) {
          final code = error['code'];
          return code == null ? '${error['message']}' : '${error['message']}（$code）';
        }
        final msg = json['error_msg'] ?? json['message'];
        if (msg != null) return '$msg';
      }
    } catch (_) {
      // 忽略解析异常
    }
    return '$fallback（HTTP ${response.statusCode}）';
  }
}
