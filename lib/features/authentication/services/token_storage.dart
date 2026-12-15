import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  TokenStorage._();

  static final TokenStorage instance =
  TokenStorage._();

  final FlutterSecureStorage _storage =
  const FlutterSecureStorage();

  static const String _tokenKey =
      'falcon_access_token';

  Future<void> saveToken(String token) async {
    await _storage.write(
      key: _tokenKey,
      value: token,
    );
  }

  Future<String?> getToken() async {
    return await _storage.read(
      key: _tokenKey,
    );
  }

  Future<bool> hasToken() async {
    final token = await getToken();

    return token != null && token.isNotEmpty;
  }

  Future<void> clearToken() async {
    await _storage.delete(
      key: _tokenKey,
    );
  }
}