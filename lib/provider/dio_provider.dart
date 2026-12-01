import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/api/auth_interceptor.dart';
import 'package:pass_kuai/api/token_storage.dart';
import 'package:pass_kuai/config/environment.dart';
import 'package:pass_kuai/provider/auth_provider.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

BaseOptions _baseOptions() => BaseOptions(
  baseUrl: Environment.baseUrl,
  contentType: 'application/json',
  connectTimeout: const Duration(seconds: 10),
  receiveTimeout: const Duration(seconds: 90),
);

void _addLogging(Dio dio) {
  if (Environment.logNetwork) {
    dio.interceptors.add(LogInterceptor(requestBody: true, responseBody: true));
  }
}

final plainDioProvider = Provider<Dio>((ref) {
  final dio = Dio(_baseOptions());
  _addLogging(dio);
  ref.onDispose(dio.close);
  return dio;
});

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(_baseOptions());

  dio.interceptors.add(
    AuthInterceptor(
      storage: ref.watch(tokenStorageProvider),
      plainDio: ref.watch(plainDioProvider),
      onSessionExpired: () => ref.read(authProvider.notifier).sessionExpired(),
    ),
  );
  _addLogging(dio);
  ref.onDispose(dio.close);

  return dio;
});
