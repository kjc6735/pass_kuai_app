import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/service/apple_login_service.dart';

final appleLoginServiceProvider = Provider<AppleLoginService>(
  (ref) => AppleLoginService(),
);
