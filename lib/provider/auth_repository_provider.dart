import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/provider/dio_provider.dart';
import 'package:pass_kuai/repository/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    dio: ref.watch(dioProvider),
    plainDio: ref.watch(plainDioProvider),
  );
});
