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

  test('summary는 모드별 due·total을 읽고, 없는 모드는 0으로 둔다', () async {
    server.responses['/me/review/summary'] = {
      'word': {'due': 7, 'total': 20},
      'sentence': {'due': 3, 'total': 5},
    };

    final summary = await repo.fetchSummary();

    expect(summary.word.due, 7);
    expect(summary.sentence.total, 5);
    expect(summary.dictation.due, 0);
    expect(summary.cardDue, 10);
  });

  test('복습할 문장은 sentence 모드로 받아 단어를 position 순서로 둔다', () async {
    server.responses['/me/review/due'] = {
      'items': [
        {
          'itemType': 'sentence',
          'itemId': 9,
          'card': {
            'id': 9,
            'sentence': '我想喝咖啡',
            'translation': '나는 커피를 마시고 싶다',
            'pinyin': 'wǒ xiǎng hē kāfēi',
            'notes': [],
            'words': [
              {
                'position': 1,
                'text': '咖啡',
                'pinyin': 'kāfēi',
                'meaning': '커피',
                'syllables': [],
              },
              {
                'position': 0,
                'text': '想',
                'pinyin': 'xiǎng',
                'meaning': '~하고 싶다',
                'syllables': [],
              },
            ],
          },
        },
      ],
    };

    final sentences = await repo.fetchDueSentences();

    expect(server.requests.single.queryParameters, {'mode': 'sentence'});
    expect(sentences.single.id, 9);
    expect(sentences.single.pinyin, 'wǒ xiǎng hē kāfēi');
    expect(sentences.single.words.map((w) => w.text), ['想', '咖啡']);
  });

  test('문장 카드 결과는 sentence 모드와 known/unknown으로 기록한다', () async {
    await repo.recordSentenceCard(9, known: false);

    expect(server.requests.single.data, {
      'mode': 'sentence',
      'itemType': 'sentence',
      'itemId': 9,
      'result': 'unknown',
    });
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

  test('받아쓰기는 dictation, 다시 하기는 retry 모드로 받고 correct/wrong으로 기록한다', () async {
    await repo.fetchDueDictation();
    await repo.fetchDueDictation(retry: true);
    await repo.recordDictation(9, correct: false);
    await repo.recordDictation(9, correct: true, retry: true);

    expect(server.requests[0].queryParameters, {'mode': 'dictation'});
    expect(server.requests[1].queryParameters, {'mode': 'retry'});
    expect(server.requests.skip(2).map((r) => r.data), [
      {
        'mode': 'dictation',
        'itemType': 'sentence',
        'itemId': 9,
        'result': 'wrong',
      },
      {
        'mode': 'retry',
        'itemType': 'sentence',
        'itemId': 9,
        'result': 'correct',
      },
    ]);
  });
}
