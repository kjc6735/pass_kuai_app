import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/model/auth.dart';
import 'package:pass_kuai/provider/apple_login_service_provider.dart';
import 'package:pass_kuai/provider/auth_repository_provider.dart';
import 'package:pass_kuai/provider/dio_provider.dart';
import 'package:pass_kuai/provider/google_login_service_provider.dart';
import 'package:pass_kuai/provider/kakao_login_service_provider.dart';
import 'package:pass_kuai/service/login_exception.dart';

final authProvider = AsyncNotifierProvider<AuthNotifier, AuthUser?>(
  AuthNotifier.new,
);

class AuthNotifier extends AsyncNotifier<AuthUser?> {
  @override
  Future<AuthUser?> build() async {
    final storage = ref.watch(tokenStorageProvider);
    if (await storage.read() == null) return null;
    try {
      return await ref.watch(authRepositoryProvider).me();
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await storage.clear();
        return null;
      }
      rethrow;
    }
  }

  Future<void> loginWithKakao() async {
    final token = await ref.read(kakaoLoginServiceProvider).login();
    if (token == null) return;
    await _completeLogin(SocialProvider.kakao, token: token);
  }

  Future<void> loginWithGoogle() async {
    final token = await ref.read(googleLoginServiceProvider).login();
    if (token == null) return;
    await _completeLogin(SocialProvider.google, token: token);
  }

  Future<void> loginWithApple() async {
    final credential = await ref.read(appleLoginServiceProvider).login();
    if (credential == null) return;
    await _completeLogin(
      SocialProvider.apple,
      token: credential.identityToken,
      authorizationCode: credential.authorizationCode,
    );
  }

  Future<void> _completeLogin(
    SocialProvider provider, {
    required String token,
    String? authorizationCode,
  }) async {
    final result = await ref
        .read(authRepositoryProvider)
        .socialLogin(
          provider,
          token: token,
          authorizationCode: authorizationCode,
        );
    await ref.read(tokenStorageProvider).write(result.tokens);
    state = AsyncData(result.user);
  }

  Future<void> reloadUser() async {
    state = AsyncData(await ref.read(authRepositoryProvider).me());
  }

  Future<void> logout() async {
    final storage = ref.read(tokenStorageProvider);
    final tokens = await storage.read();
    if (tokens != null) {
      try {
        await ref.read(authRepositoryProvider).logout(tokens.refreshToken);
      } catch (_) {}
    }
    await _clearSession();
  }

  Future<bool> deleteAccount({DeleteReason? reason}) async {
    final provider = SocialProvider.fromName(state.valueOrNull?.provider ?? '');
    if (provider == null) {
      throw const LoginException('로그인 정보를 확인할 수 없어요. 다시 로그인해 주세요.');
    }

    final String? token;
    String? authorizationCode;
    switch (provider) {
      case SocialProvider.kakao:
        token = await ref.read(kakaoLoginServiceProvider).login();
      case SocialProvider.google:
        token = await ref.read(googleLoginServiceProvider).login();
      case SocialProvider.apple:
        final credential = await ref.read(appleLoginServiceProvider).login();
        token = credential?.identityToken;
        authorizationCode = credential?.authorizationCode;
    }
    if (token == null) return false;

    await ref
        .read(authRepositoryProvider)
        .deleteAccount(
          socialToken: token,
          authorizationCode: authorizationCode,
          reason: reason,
        );
    await _clearSession();
    return true;
  }

  Future<void> _clearSession() async {
    await ref.read(tokenStorageProvider).clear();
    await ref.read(kakaoLoginServiceProvider).logout();
    await ref.read(googleLoginServiceProvider).logout();
    state = const AsyncData(null);
  }

  void sessionExpired() {
    state = const AsyncData(null);
  }
}
