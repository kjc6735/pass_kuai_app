import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:pass_kuai/config/environment.dart';
import 'package:pass_kuai/service/login_exception.dart';

class GoogleLoginService {
  GoogleLoginService({GoogleSignIn? signIn})
    : _signIn = signIn ?? GoogleSignIn.instance;

  final GoogleSignIn _signIn;
  Future<void>? _initialized;

  bool get _configured =>
      Environment.googleServerClientId.isNotEmpty &&
      (!Platform.isIOS || Environment.googleIosClientId.isNotEmpty);

  Future<void> _ensureInitialized() {
    return _initialized ??= _signIn.initialize(
      clientId: Platform.isIOS ? Environment.googleIosClientId : null,
      serverClientId: Environment.googleServerClientId,
    );
  }

  Future<String?> login() async {
    if (!_configured) {
      throw const LoginException('Google 로그인 설정이 아직 없어요.');
    }
    await _ensureInitialized();
    try {
      final account = await _signIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const LoginException('Google 로그인 정보를 받지 못했어요.');
      }
      return idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  Future<void> logout() async {
    if (!_configured) return;
    try {
      await _ensureInitialized();
      await _signIn.signOut();
    } catch (_) {}
  }
}
