import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/provider/dio_provider.dart';
import 'package:pass_kuai/repository/agreement_repository.dart';

final agreementRepositoryProvider = Provider<AgreementRepository>((ref) {
  return AgreementRepository(dio: ref.watch(dioProvider));
});
