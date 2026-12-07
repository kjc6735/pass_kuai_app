import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/provider/dio_provider.dart';
import 'package:pass_kuai/repository/app_version_repository.dart';

final appVersionRepositoryProvider = Provider<AppVersionRepository>(
  (ref) => AppVersionRepository(dio: ref.watch(plainDioProvider)),
);
