import 'package:dio/dio.dart';
import 'package:pass_kuai/model/review.dart';
import 'package:pass_kuai/model/vocab.dart';

class ReviewRepository {
  final Dio dio;

  ReviewRepository({required this.dio});

  Future<ReviewSummary> fetchSummary() async {
    final res = await dio.get<Map<String, dynamic>>('/me/review/summary');
    return ReviewSummary.fromJson(res.data ?? {});
  }

  Future<List<VocabWord>> fetchDueWords() async {
    final cards = await _fetchDueCards(ReviewMode.word);
    return [for (final card in cards) VocabWord.fromJson(card)];
  }

  Future<List<VocabSentence>> fetchDueSentences() async {
    final cards = await _fetchDueCards(ReviewMode.sentence);
    return [for (final card in cards) VocabSentence.fromJson(card)];
  }

  Future<List<VocabSentence>> fetchDueDictation({bool retry = false}) async {
    final cards = await _fetchDueCards(
      retry ? ReviewMode.retry : ReviewMode.dictation,
    );
    return [for (final card in cards) VocabSentence.fromJson(card)];
  }

  Future<void> recordWord(int wordId, {required bool known}) =>
      _record(ReviewMode.word, 'word', wordId, known ? 'known' : 'unknown');

  Future<void> recordSentenceCard(int sentenceId, {required bool known}) =>
      _record(
        ReviewMode.sentence,
        'sentence',
        sentenceId,
        known ? 'known' : 'unknown',
      );

  Future<void> recordDictation(
    int sentenceId, {
    required bool correct,
    bool retry = false,
  }) => _record(
    retry ? ReviewMode.retry : ReviewMode.dictation,
    'sentence',
    sentenceId,
    correct ? 'correct' : 'wrong',
  );

  Future<List<Map<String, dynamic>>> _fetchDueCards(ReviewMode mode) async {
    final res = await dio.get<Map<String, dynamic>>(
      '/me/review/due',
      queryParameters: {'mode': mode.api},
    );
    return [
      for (final item in res.data?['items'] as List<dynamic>? ?? [])
        (item as Map<String, dynamic>)['card'] as Map<String, dynamic>,
    ];
  }

  Future<void> _record(
    ReviewMode mode,
    String itemType,
    int itemId,
    String result,
  ) => dio.post(
    '/me/review/logs',
    data: {
      'mode': mode.api,
      'itemType': itemType,
      'itemId': itemId,
      'result': result,
    },
  );
}
