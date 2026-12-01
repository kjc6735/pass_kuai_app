import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/service/google_login_service.dart';

final googleLoginServiceProvider = Provider<GoogleLoginService>(
  (ref) => GoogleLoginService(),
);
