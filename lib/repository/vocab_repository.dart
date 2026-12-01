import 'package:dio/dio.dart';
import 'package:pass_kuai/model/vocab.dart';

class VocabRepository {
  final Dio dio;

  VocabRepository({required this.dio});

  Future<List<VocabWord>> fetchWords() =>
      _fetchAll('/vocab/words', VocabWord.fromJson);

  Future<List<VocabSentence>> fetchSentences() =>
      _fetchAll('/vocab/sentences', VocabSentence.fromJson);

  Future<SaveWordResult> saveWord(SentenceSource source, int wordIndex) async {
    final data = switch (source) {
      AnalysisSentenceSource(:final analysisId, :final sentenceIndex) => {
        'analysisId': analysisId,
        'sentenceIndex': sentenceIndex,
        'wordIndex': wordIndex,
      },
      SavedSentenceSource(:final sentenceId) => {
        'sentenceId': sentenceId,
        'position': wordIndex,
      },
    };
    final res = await dio.post('/vocab/words', data: data);
    return SaveWordResult.fromJson(res.data as Map<String, dynamic>);
  }

  Future<SaveSentenceResult> saveSentence(AnalysisSentenceSource source) async {
    final res = await dio.post(
      '/vocab/sentences',
      data: {
        'analysisId': source.analysisId,
        'sentenceIndex': source.sentenceIndex,
      },
    );
    return SaveSentenceResult.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteWord(int id) => dio.delete('/vocab/words/$id');

  Future<void> deleteSentence(int id) => dio.delete('/vocab/sentences/$id');

  Future<List<T>> _fetchAll<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    final items = <T>[];
    String? cursor;
    do {
      final res = await dio.get(path, queryParameters: {'cursor': ?cursor});
      final body = res.data as Map<String, dynamic>;
      for (final item in body['items'] as List<dynamic>? ?? []) {
        items.add(fromJson(item as Map<String, dynamic>));
      }
      cursor = body['nextCursor'] as String?;
    } while (cursor != null);
    return items;
  }
}
