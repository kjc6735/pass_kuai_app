import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pass_kuai/model/auth.dart';

class TokenStorage {
  TokenStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  static const _legacyDeviceKey = 'device_token';

  final FlutterSecureStorage _storage;
  AuthTokens? _cached;
  bool _loaded = false;

  Future<AuthTokens?> read() async {
    if (_loaded) return _cached;
    final access = await _storage.read(key: _accessKey);
    final refresh = await _storage.read(key: _refreshKey);
    final tokens = AuthTokens(
      accessToken: access ?? '',
      refreshToken: refresh ?? '',
    );
    _cached = tokens.isValid ? tokens : null;
    _loaded = true;
    return _cached;
  }

  Future<void> write(AuthTokens tokens) async {
    _cached = tokens;
    _loaded = true;
    await _storage.write(key: _accessKey, value: tokens.accessToken);
    await _storage.write(key: _refreshKey, value: tokens.refreshToken);
  }

  Future<void> clear() async {
    _cached = null;
    _loaded = true;
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
    await _storage.delete(key: _legacyDeviceKey);
  }
}
