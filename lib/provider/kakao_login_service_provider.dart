import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/service/kakao_login_service.dart';

final kakaoLoginServiceProvider = Provider<KakaoLoginService>(
  (ref) => KakaoLoginService(),
);
