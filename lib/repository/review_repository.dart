import 'package:dio/dio.dart';
import 'package:pass_kuai/model/vocab.dart';

class ReviewRepository {
  final Dio dio;

  ReviewRepository({required this.dio});

  Future<int> fetchDueWordCount() async {
    final res = await dio.get('/me/review/summary');
    final body = res.data as Map<String, dynamic>;
    final word = body['word'] as Map<String, dynamic>? ?? const {};
    return (word['due'] as num? ?? 0).toInt();
  }

  Future<List<VocabWord>> fetchDueWords() async {
    final res = await dio.get(
      '/me/review/due',
      queryParameters: {'mode': 'word'},
    );
    final body = res.data as Map<String, dynamic>;
    return [
      for (final item in body['items'] as List<dynamic>? ?? [])
        VocabWord.fromJson(
          (item as Map<String, dynamic>)['card'] as Map<String, dynamic>,
        ),
    ];
  }

  Future<void> recordWord(int wordId, {required bool known}) => dio.post(
    '/me/review/logs',
    data: {
      'mode': 'word',
      'itemType': 'word',
      'itemId': wordId,
      'result': known ? 'known' : 'unknown',
    },
  );
}
