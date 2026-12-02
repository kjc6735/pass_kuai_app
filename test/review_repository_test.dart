import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/repository/review_repository.dart';

class _FakeServer implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final responses = <String, Object>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(responses[options.path] ?? {}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _FakeServer server;
  late ReviewRepository repo;

  setUp(() {
    server = _FakeServer();
    repo = ReviewRepository(dio: Dio()..httpClientAdapter = server);
  });

  test('오늘 복습할 단어 수는 summary의 word.due를 쓴다', () async {
    server.responses['/me/review/summary'] = {
      'word': {'due': 7, 'total': 20},
      'sentence': {'due': 3, 'total': 5},
    };

    expect(await repo.fetchDueWordCount(), 7);
  });

  test('복습할 단어는 word 모드로 받아 카드 내용을 단어로 바꾼다', () async {
    server.responses['/me/review/due'] = {
      'items': [
        {
          'itemType': 'word',
          'itemId': 4,
          'level': 1,
          'card': {
            'id': 4,
            'text': '你好',
            'pinyin': 'nǐ hǎo',
            'meaning': '안녕',
            'syllables': [
              {'hanzi': '你', 'pinyin': 'nǐ', 'tone': 3},
              {'hanzi': '好', 'pinyin': 'hǎo', 'tone': 3},
            ],
          },
        },
      ],
    };

    final words = await repo.fetchDueWords();

    expect(server.requests.single.queryParameters, {'mode': 'word'});
    expect(words.single.id, 4);
    expect(words.single.text, '你好');
    expect(words.single.syllables, hasLength(2));
  });

  test('복습 결과는 단어 id와 known/unknown으로 기록한다', () async {
    await repo.recordWord(4, known: true);
    await repo.recordWord(5, known: false);

    expect(server.requests.map((r) => r.path), everyElement('/me/review/logs'));
    expect(server.requests.map((r) => r.data), [
      {'mode': 'word', 'itemType': 'word', 'itemId': 4, 'result': 'known'},
      {'mode': 'word', 'itemType': 'word', 'itemId': 5, 'result': 'unknown'},
    ]);
  });
}
