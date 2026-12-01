import 'package:flutter/services.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
import 'package:pass_kuai/config/environment.dart';
import 'package:pass_kuai/service/login_exception.dart';

class KakaoLoginService {
  Future<String?> login() async {
    if (Environment.kakaoNativeAppKey.isEmpty) {
      throw const LoginException('카카오 앱 키가 설정되지 않았어요.');
    }
    try {
      final token = await isKakaoTalkInstalled()
          ? await _loginWithTalkOrAccount()
          : await UserApi.instance.loginWithKakaoAccount();
      return token.accessToken;
    } catch (e) {
      if (_isCancelled(e)) return null;
      rethrow;
    }
  }

  Future<OAuthToken> _loginWithTalkOrAccount() async {
    try {
      return await UserApi.instance.loginWithKakaoTalk();
    } catch (e) {
      if (_isCancelled(e)) rethrow;
      return UserApi.instance.loginWithKakaoAccount();
    }
  }

  Future<void> logout() async {
    if (Environment.kakaoNativeAppKey.isEmpty) return;
    try {
      await UserApi.instance.logout();
    } catch (_) {}
  }

  bool _isCancelled(Object e) =>
      (e is KakaoClientException && e.reason == ClientErrorCause.cancelled) ||
      (e is PlatformException && e.code == 'CANCELED');
}
