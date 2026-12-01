class RequiredAgreement {
  const RequiredAgreement({
    required this.type,
    required this.version,
    required this.url,
    required this.agreed,
  });

  final String type;
  final String version;
  final String? url;
  final bool agreed;

  factory RequiredAgreement.fromJson(Map<String, dynamic> json) =>
      RequiredAgreement(
        type: json['type'] as String? ?? '',
        version: json['version'] as String? ?? '',
        url: json['url'] as String?,
        agreed: json['agreed'] as bool? ?? false,
      );

  String get title => switch (type) {
    'terms' => '서비스 이용약관',
    'privacy' => '개인정보 수집·이용',
    'overseas_transfer' => '개인정보 국외 이전',
    'age_14' => '만 14세 이상이에요',
    _ => type,
  };

  Map<String, dynamic> toAgreeJson() => {'type': type, 'version': version};
}
