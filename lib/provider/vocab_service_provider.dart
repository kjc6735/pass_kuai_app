import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/provider/vocab_repository_provider.dart';
import 'package:pass_kuai/service/vocab_service.dart';

final vocabServiceProvider = Provider<VocabService>((ref) {
  return VocabService(vocabRepository: ref.watch(vocabRepositoryProvider));
});
