import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/api/auth_interceptor.dart';
import 'package:pass_kuai/api/token_storage.dart';
import 'package:pass_kuai/model/auth.dart';

class _MemoryStorage extends Fake implements FlutterSecureStorage {
  final values = <String, String>{};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values.remove(key);
}

class _FakeServer implements HttpClientAdapter {
  String validAccess = 'access-1';
  bool refreshFails = false;
  bool retryFails = false;
  int refreshCalls = 0;
  final paths = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add(options.path);
    if (options.path == '/auth/refresh') {
      refreshCalls++;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      if (refreshFails) return _json(401, {'code': 'UNAUTHORIZED'});
      validAccess = 'access-${refreshCalls + 1}';
      return _json(200, {
        'accessToken': validAccess,
        'refreshToken': 'refresh-${refreshCalls + 1}',
      });
    }
    final auth = options.headers['Authorization'];
    if (auth != 'Bearer $validAccess') {
      return _json(401, {'code': 'UNAUTHORIZED'});
    }
    if (retryFails && options.extra['auth_retried'] == true) {
      return _json(500, {'code': 'INTERNAL'});
    }
    return _json(200, {'ok': true});
  }

  ResponseBody _json(int status, Map<String, dynamic> body) =>
      ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

void main() {
  late _FakeServer server;
  late TokenStorage storage;
  late Dio dio;
  late int expiredCalls;

  setUp(() async {
    server = _FakeServer();
    storage = TokenStorage(_MemoryStorage());
    expiredCalls = 0;
    final plain = Dio()..httpClientAdapter = server;
    dio = Dio()..httpClientAdapter = server;
    dio.interceptors.add(
      AuthInterceptor(
        storage: storage,
        plainDio: plain,
        onSessionExpired: () => expiredCalls++,
      ),
    );
  });

  test('access token을 헤더에 붙인다', () async {
    await storage.write(
      const AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1'),
    );

    final res = await dio.get<dynamic>('/me');

    expect(res.statusCode, 200);
    expect(server.refreshCalls, 0);
  });

  test('401이면 refresh 후 새 토큰으로 다시 보낸다', () async {
    await storage.write(
      const AuthTokens(accessToken: 'old', refreshToken: 'refresh-1'),
    );

    final res = await dio.get<dynamic>('/me');

    expect(res.statusCode, 200);
    expect(server.refreshCalls, 1);
    expect((await storage.read())?.accessToken, 'access-2');
  });

  test('동시에 401이 여러 개 와도 refresh는 한 번만 한다', () async {
    await storage.write(
      const AuthTokens(accessToken: 'old', refreshToken: 'refresh-1'),
    );

    final results = await Future.wait([
      dio.get<dynamic>('/a'),
      dio.get<dynamic>('/b'),
      dio.get<dynamic>('/c'),
    ]);

    expect(results.map((r) => r.statusCode), everyElement(200));
    expect(server.refreshCalls, 1);
  });

  test('refresh가 401이면 토큰을 지우고 세션 만료를 알린다', () async {
    server.refreshFails = true;
    await storage.write(
      const AuthTokens(accessToken: 'old', refreshToken: 'refresh-1'),
    );

    await expectLater(
      dio.get<dynamic>('/me'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          401,
        ),
      ),
    );
    expect(await storage.read(), isNull);
    expect(expiredCalls, 1);
  });

  test('다시 보낸 요청이 실패해도 멈추지 않고 에러로 끝난다', () async {
    server.retryFails = true;
    await storage.write(
      const AuthTokens(accessToken: 'old', refreshToken: 'refresh-1'),
    );

    await expectLater(
      dio.get<dynamic>('/me').timeout(const Duration(seconds: 2)),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          500,
        ),
      ),
    );
  });

  test('토큰이 없으면 헤더 없이 보내고, 401이면 세션 만료를 알린다', () async {
    await expectLater(dio.get<dynamic>('/me'), throwsA(isA<DioException>()));
    expect(server.refreshCalls, 0);
    expect(expiredCalls, 1);
  });
}
