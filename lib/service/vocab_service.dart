import 'package:flutter/foundation.dart';
import 'package:pass_kuai/database/database.dart';
import 'package:pass_kuai/mapper/word_mapper.dart';
import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/repository/saved_word_repository.dart';
import 'package:pass_kuai/repository/vocab_repository.dart';
import 'package:pass_kuai/repository/word_repository.dart';

class VocabSourceMissingException implements Exception {
  const VocabSourceMissingException();
}

class VocabService {
  final VocabRepository vocabRepository;
  final AppDatabase database;
  final WordRepository wordRepository;
  final SavedWordRepository savedWordRepository;

  VocabService({
    required this.vocabRepository,
    required this.database,
    required this.wordRepository,
    required this.savedWordRepository,
  });

  Future<List<VocabWord>> fetchWords() => vocabRepository.fetchWords();

  Future<List<VocabSentence>> fetchSentences() =>
      vocabRepository.fetchSentences();

  Future<SaveWordResult> saveWord(
    SentenceAnalysis sentence,
    int wordIndex,
  ) async {
    final source = sentence.source;
    if (source == null) throw const VocabSourceMissingException();
    final result = await vocabRepository.saveWord(source, wordIndex);
    await _mirrorSave(result.item);
    return result;
  }

  Future<SaveSentenceResult?> saveSentence(SentenceAnalysis sentence) async {
    return switch (sentence.source) {
      AnalysisSentenceSource source => vocabRepository.saveSentence(source),
      SavedSentenceSource() => null,
      null => throw const VocabSourceMissingException(),
    };
  }

  Future<void> deleteWord(VocabWord word) async {
    await vocabRepository.deleteWord(word.id);
    await _mirrorDelete(word);
  }

  Future<void> deleteSentence(int id) => vocabRepository.deleteSentence(id);

  Future<void> _mirrorSave(VocabWord word) async {
    try {
      await database.transaction(() async {
        final wordId = await wordRepository.insertIfAbsent(
          word.toAnalysis().toCompanion(),
        );
        await savedWordRepository.save(wordId);
      });
    } catch (e, st) {
      debugPrint('복습용 단어 로컬 저장 실패: $e\n$st');
    }
  }

  Future<void> _mirrorDelete(VocabWord word) async {
    try {
      final wordId = await wordRepository.findIdByKey(
        word: word.text,
        pinyin: word.pinyin,
        translation: word.meaning,
      );
      if (wordId != null) await savedWordRepository.deleteByWordId(wordId);
    } catch (e, st) {
      debugPrint('복습용 단어 로컬 삭제 실패: $e\n$st');
    }
  }
}
