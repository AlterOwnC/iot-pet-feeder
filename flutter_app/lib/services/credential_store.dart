import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/credentials.dart';

/// 凭据本机存储：走 Android Keystore 加密，不落明文。
class CredentialStore {
  CredentialStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _key = 'hw_iotda_credentials_v1';

  final FlutterSecureStorage _storage;

  Future<HwCredentials?> load() async {
    final raw = await _storage.read(key: _key);
    return HwCredentials.tryDecode(raw);
  }

  Future<void> save(HwCredentials credentials) async {
    await _storage.write(key: _key, value: credentials.encode());
  }

  Future<void> clear() async {
    await _storage.delete(key: _key);
  }
}
