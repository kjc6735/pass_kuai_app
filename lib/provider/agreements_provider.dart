import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/model/agreement.dart';
import 'package:pass_kuai/provider/agreement_repository_provider.dart';

final agreementsProvider = FutureProvider.autoDispose<List<RequiredAgreement>>((
  ref,
) {
  return ref.watch(agreementRepositoryProvider).status();
});
