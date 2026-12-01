enum SocialProvider {
  kakao('카카오'),
  apple('Apple'),
  google('Google');

  const SocialProvider(this.label);

  final String label;

  static SocialProvider? fromName(String name) {
    for (final p in values) {
      if (p.name == name) return p;
    }
    return null;
  }
}

enum DeleteReason {
  notUsing('not_using', '잘 쓰지 않아요'),
  missingFeature('missing_feature', '원하는 기능이 없어요'),
  privacy('privacy', '개인정보가 걱정돼요'),
  other('other', '기타');

  const DeleteReason(this.code, this.label);

  final String code;
  final String label;
}

class AuthTokens {
  const AuthTokens({required this.accessToken, required this.refreshToken});

  final String accessToken;
  final String refreshToken;

  factory AuthTokens.fromJson(Map<String, dynamic> json) => AuthTokens(
    accessToken: json['accessToken'] as String? ?? '',
    refreshToken: json['refreshToken'] as String? ?? '',
  );

  bool get isValid => accessToken.isNotEmpty && refreshToken.isNotEmpty;
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.provider,
    required this.agreementsRequired,
  });

  final String id;
  final String provider;
  final bool agreementsRequired;

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id'] as String? ?? '',
    provider: json['provider'] as String? ?? '',
    agreementsRequired: json['agreementsRequired'] as bool? ?? true,
  );
}

class SocialLoginResult {
  const SocialLoginResult({
    required this.tokens,
    required this.user,
    required this.isNewUser,
  });

  final AuthTokens tokens;
  final AuthUser user;
  final bool isNewUser;

  factory SocialLoginResult.fromJson(Map<String, dynamic> json) =>
      SocialLoginResult(
        tokens: AuthTokens.fromJson(json),
        user: AuthUser.fromJson(
          json['user'] as Map<String, dynamic>? ?? const {},
        ),
        isNewUser: json['isNewUser'] as bool? ?? false,
      );
}
