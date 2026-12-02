import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/repository/vocab_repository.dart';

class VocabSourceMissingException implements Exception {
  const VocabSourceMissingException();
}

class VocabService {
  final VocabRepository vocabRepository;

  VocabService({required this.vocabRepository});

  Future<List<VocabWord>> fetchWords() => vocabRepository.fetchWords();

  Future<List<VocabSentence>> fetchSentences() =>
      vocabRepository.fetchSentences();

  Future<SaveWordResult> saveWord(
    SentenceAnalysis sentence,
    int wordIndex,
  ) async {
    final source = sentence.source;
    if (source == null) throw const VocabSourceMissingException();
    return vocabRepository.saveWord(source, wordIndex);
  }

  Future<SaveSentenceResult?> saveSentence(SentenceAnalysis sentence) async {
    return switch (sentence.source) {
      AnalysisSentenceSource source => vocabRepository.saveSentence(source),
      SavedSentenceSource() => null,
      null => throw const VocabSourceMissingException(),
    };
  }

  Future<void> deleteWord(VocabWord word) =>
      vocabRepository.deleteWord(word.id);

  Future<void> deleteSentence(int id) => vocabRepository.deleteSentence(id);
}
