/// 华为云接口异常。携带 HTTP 状态码，便于区分鉴权失败与业务错误。
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.errorCode});

  final String message;
  final int? statusCode;
  final String? errorCode;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// 命令下发结果
class CommandResult {
  const CommandResult({required this.commandId, this.raw});

  final String commandId;
  final Map<String, dynamic>? raw;
}
