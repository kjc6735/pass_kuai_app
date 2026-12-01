import 'package:dio/dio.dart';
import 'package:pass_kuai/model/agreement.dart';

class AgreementRepository {
  final Dio dio;

  AgreementRepository({required this.dio});

  Future<List<RequiredAgreement>> status() async {
    final res = await dio.get<Map<String, dynamic>>('/me/agreements');
    return (res.data?['required'] as List<dynamic>? ?? const [])
        .map((e) => RequiredAgreement.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> agree(List<RequiredAgreement> items) async {
    await dio.post<void>(
      '/me/agreements',
      data: {'agreements': items.map((e) => e.toAgreeJson()).toList()},
    );
  }
}
