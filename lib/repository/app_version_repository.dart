import 'package:dio/dio.dart';
import 'package:pass_kuai/model/app_version.dart';

class AppVersionRepository {
  final Dio dio;

  AppVersionRepository({required this.dio});

  Future<StoreRelease> fetch({required bool ios}) async {
    final res = await dio.get<Map<String, dynamic>>('/app/version');
    return StoreRelease.fromJson(res.data?[ios ? 'ios' : 'android']);
  }
}
