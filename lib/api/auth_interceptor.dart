import 'package:dio/dio.dart';
import 'package:pass_kuai/api/token_storage.dart';
import 'package:pass_kuai/model/auth.dart';

class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this.storage,
    required this.plainDio,
    required this.onSessionExpired,
  });

  final TokenStorage storage;

  final Dio plainDio;

  final void Function() onSessionExpired;

  static const skipAuthKey = 'skip_auth';
  static const _retriedKey = 'auth_retried';
  static const _bearer = 'Bearer ';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[skipAuthKey] == true) return handler.next(options);
    try {
      final tokens = await storage.read();
      if (tokens != null) {
        options.headers['Authorization'] = '$_bearer${tokens.accessToken}';
      }
      handler.next(options);
    } catch (e) {
      handler.reject(DioException(requestOptions: options, error: e));
    }
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    if (err.response?.statusCode != 401 ||
        options.extra[_retriedKey] == true ||
        options.extra[skipAuthKey] == true) {
      return handler.next(err);
    }

    try {
      final fresh = await _freshTokens(options);
      if (fresh == null) return handler.next(err);

      options.headers['Authorization'] = '$_bearer${fresh.accessToken}';
      options.extra[_retriedKey] = true;
      final data = options.data;
      if (data is FormData) options.data = data.clone();

      final response = await plainDio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    } catch (_) {
      handler.next(err);
    }
  }

  Future<AuthTokens?> _freshTokens(RequestOptions failed) async {
    final current = await storage.read();
    if (current == null) {
      onSessionExpired();
      return null;
    }

    final sent = failed.headers['Authorization'];
    if (sent is String && sent != '$_bearer${current.accessToken}') {
      return current;
    }

    try {
      final res = await plainDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': current.refreshToken},
      );
      final tokens = AuthTokens.fromJson(res.data ?? const {});
      if (!tokens.isValid) throw StateError('서버가 토큰을 주지 않았어요.');
      await storage.write(tokens);
      return tokens;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await storage.clear();
        onSessionExpired();
        return null;
      }
      rethrow;
    }
  }
}
