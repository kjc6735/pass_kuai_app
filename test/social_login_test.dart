import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/api/token_storage.dart';
import 'package:pass_kuai/model/auth.dart';
import 'package:pass_kuai/provider/apple_login_service_provider.dart';
import 'package:pass_kuai/provider/auth_provider.dart';
import 'package:pass_kuai/provider/auth_repository_provider.dart';
import 'package:pass_kuai/provider/dio_provider.dart';
import 'package:pass_kuai/provider/google_login_service_provider.dart';
import 'package:pass_kuai/repository/auth_repository.dart';
import 'package:pass_kuai/service/apple_login_service.dart';
import 'package:pass_kuai/service/google_login_service.dart';

class _FakeAuthRepository extends Fake implements AuthRepository {
  final calls = <(SocialProvider, String, String?)>[];

  @override
  Future<SocialLoginResult> socialLogin(
    SocialProvider provider, {
    required String token,
    String? authorizationCode,
  }) async {
    calls.add((provider, token, authorizationCode));
    return SocialLoginResult(
      tokens: const AuthTokens(accessToken: 'a', refreshToken: 'r'),
      user: AuthUser(
        id: 'u1',
        provider: provider.name,
        agreementsRequired: false,
      ),
      isNewUser: true,
    );
  }
}

class _FakeTokenStorage extends Fake implements TokenStorage {
  AuthTokens? saved;

  @override
  Future<AuthTokens?> read() async => saved;

  @override
  Future<void> write(AuthTokens tokens) async => saved = tokens;
}

class _FakeGoogle extends Fake implements GoogleLoginService {
  _FakeGoogle(this.token);
  final String? token;

  @override
  Future<String?> login() async => token;
}

class _FakeApple extends Fake implements AppleLoginService {
  _FakeApple(this.credential);
  final AppleCredential? credential;

  @override
  Future<AppleCredential?> login() async => credential;
}

void main() {
  late _FakeAuthRepository repo;
  late _FakeTokenStorage storage;

  ProviderContainer container({String? googleToken, AppleCredential? apple}) {
    final c = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        tokenStorageProvider.overrideWithValue(storage),
        googleLoginServiceProvider.overrideWithValue(_FakeGoogle(googleToken)),
        appleLoginServiceProvider.overrideWithValue(_FakeApple(apple)),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    repo = _FakeAuthRepository();
    storage = _FakeTokenStorage();
  });

  test('Google은 ID 토큰을 서버로 보내고 로그인 상태가 된다', () async {
    final c = container(googleToken: 'google-id-token');
    await c.read(authProvider.future);

    await c.read(authProvider.notifier).loginWithGoogle();

    expect(repo.calls.single, (SocialProvider.google, 'google-id-token', null));
    expect(storage.saved?.accessToken, 'a');
    expect(c.read(authProvider).value?.id, 'u1');
  });

  test('Apple은 identityToken과 authorizationCode를 함께 보낸다', () async {
    final c = container(
      apple: const AppleCredential(
        identityToken: 'apple-id-token',
        authorizationCode: 'apple-code',
      ),
    );
    await c.read(authProvider.future);

    await c.read(authProvider.notifier).loginWithApple();

    expect(repo.calls.single, (
      SocialProvider.apple,
      'apple-id-token',
      'apple-code',
    ));
    expect(c.read(authProvider).value?.provider, 'apple');
  });

  test('사용자가 취소하면 서버에 요청하지 않고 로그아웃 상태로 남는다', () async {
    final c = container();
    await c.read(authProvider.future);

    await c.read(authProvider.notifier).loginWithGoogle();
    await c.read(authProvider.notifier).loginWithApple();

    expect(repo.calls, isEmpty);
    expect(c.read(authProvider).value, isNull);
  });
}
