import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/provider/dio_provider.dart';
import 'package:pass_kuai/repository/vocab_repository.dart';

final vocabRepositoryProvider = Provider<VocabRepository>((ref) {
  return VocabRepository(dio: ref.watch(dioProvider));
});
