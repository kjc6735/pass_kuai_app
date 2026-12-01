import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/provider/db_provider.dart';
import 'package:pass_kuai/provider/saved_word_repository_provider.dart';
import 'package:pass_kuai/provider/vocab_repository_provider.dart';
import 'package:pass_kuai/provider/word_repository_provider.dart';
import 'package:pass_kuai/service/vocab_service.dart';

final vocabServiceProvider = Provider<VocabService>((ref) {
  return VocabService(
    vocabRepository: ref.watch(vocabRepositoryProvider),
    database: ref.watch(dbProvider),
    wordRepository: ref.watch(wordRepositoryProvider),
    savedWordRepository: ref.watch(savedWordRepositoryProvider),
  );
});
