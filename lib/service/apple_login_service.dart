import 'dart:io';

import 'package:pass_kuai/service/login_exception.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

class AppleCredential {
  const AppleCredential({
    required this.identityToken,
    required this.authorizationCode,
  });

  final String identityToken;
  final String authorizationCode;
}

class AppleLoginService {
  bool get isSupported => Platform.isIOS;

  Future<AppleCredential?> login() async {
    if (!isSupported) {
      throw const LoginException('Apple 로그인은 iPhone에서만 쓸 수 있어요.');
    }
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [],
      );
      final identityToken = credential.identityToken;
      if (identityToken == null) {
        throw const LoginException('Apple 로그인 정보를 받지 못했어요.');
      }
      return AppleCredential(
        identityToken: identityToken,
        authorizationCode: credential.authorizationCode,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
  }
}
