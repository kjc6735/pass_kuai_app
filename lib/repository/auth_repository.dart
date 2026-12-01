import 'package:dio/dio.dart';
import 'package:pass_kuai/model/auth.dart';

class AuthRepository {
  final Dio dio;
  final Dio plainDio;

  AuthRepository({required this.dio, required this.plainDio});

  Future<SocialLoginResult> socialLogin(
    SocialProvider provider, {
    required String token,
    String? authorizationCode,
  }) async {
    final res = await plainDio.post<Map<String, dynamic>>(
      '/auth/social/${provider.name}',
      data: {'token': token, 'authorizationCode': ?authorizationCode},
    );
    return SocialLoginResult.fromJson(res.data ?? const {});
  }

  Future<AuthUser> me() async {
    final res = await dio.get<Map<String, dynamic>>('/me');
    return AuthUser.fromJson(res.data ?? const {});
  }

  Future<void> logout(String refreshToken) async {
    await dio.post<void>('/auth/logout', data: {'refreshToken': refreshToken});
  }

  Future<void> deleteAccount({
    required String socialToken,
    String? authorizationCode,
    DeleteReason? reason,
  }) async {
    await dio.delete<void>(
      '/me',
      data: {
        'confirm': true,
        'socialToken': socialToken,
        'authorizationCode': ?authorizationCode,
        'reason': ?reason?.code,
      },
    );
  }
}
