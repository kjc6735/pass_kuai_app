import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/auth.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/provider/auth_provider.dart';
import 'package:pass_kuai/provider/vocab_service_provider.dart';
import 'package:pass_kuai/screens/analyze/sentence_detail_screen.dart';
import 'package:pass_kuai/service/vocab_service.dart';

class _SlowVocabService extends Fake implements VocabService {
  final sentenceGate = Completer<SaveSentenceResult?>();
  final wordGate = Completer<SaveWordResult>();
  final deletedSentences = <int>[];
  final deletedWords = <int>[];
  Completer<void>? deleteSentenceGate;
  Completer<void>? deleteWordGate;
  int sentenceCalls = 0;
  int wordCalls = 0;
  List<VocabSentence> savedSentences = const [];

  @override
  Future<SaveSentenceResult?> saveSentence(SentenceAnalysis analysis) {
    sentenceCalls++;
    return sentenceGate.future;
  }

  @override
  Future<List<VocabSentence>> fetchSentences() async => savedSentences;

  @override
  Future<List<VocabWord>> fetchWords() async => const [];

  @override
  Future<SaveWordResult> saveWord(SentenceAnalysis sentence, int wordIndex) {
    wordCalls++;
    return wordGate.future;
  }

  @override
  Future<void> deleteSentence(int id) async {
    await deleteSentenceGate?.future;
    deletedSentences.add(id);
  }

  @override
  Future<void> deleteWord(VocabWord word) async {
    await deleteWordGate?.future;
    deletedWords.add(word.id);
  }
}

class _LoggedInAuth extends AuthNotifier {
  @override
  Future<AuthUser?> build() async =>
      const AuthUser(id: 'u1', provider: 'kakao', agreementsRequired: false);
}

void main() {
  const analysis = SentenceAnalysis(
    sentence: '你好',
    translation: '안녕',
    words: [
      WordAnalysis(text: '你好', pinyin: 'nǐhǎo', meaning: '안녕', syllables: []),
    ],
    source: AnalysisSentenceSource(analysisId: 'a1', sentenceIndex: 0),
  );

  const saved = SaveSentenceResult(
    item: VocabSentence(id: 1, sentence: '你好', translation: '안녕', words: []),
    created: true,
    corrected: false,
  );

  const savedWord = SaveWordResult(
    item: VocabWord(id: 5, text: '你好', pinyin: 'nǐhǎo', meaning: '안녕'),
    created: true,
  );

  Future<_SlowVocabService> pump(WidgetTester tester) async {
    final fake = _SlowVocabService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vocabServiceProvider.overrideWithValue(fake),
          authProvider.overrideWith(_LoggedInAuth.new),
        ],
        child: const MaterialApp(
          home: SentenceDetailScreen(sentence: analysis),
        ),
      ),
    );
    return fake;
  }

  testWidgets('문장 저장은 응답을 기다리지 않고 바로 저장됨으로 바뀐다', (tester) async {
    final fake = await pump(tester);

    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
    expect(fake.sentenceCalls, 1);

    fake.sentenceGate.complete(saved);
    await tester.pumpAndSettle();
    expect(find.text('문장을 단어장에 저장했어요.'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
  });

  testWidgets('문장을 저장 중에 여러 번 눌러도 요청은 하나씩, 마지막 상태만 반영한다', (tester) async {
    final fake = await pump(tester);

    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);

    fake.sentenceGate.complete(saved);
    await tester.pumpAndSettle();
    expect(fake.sentenceCalls, 1);
    expect(fake.deletedSentences, isEmpty);
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
  });

  testWidgets('문장 저장 중에 다시 눌러 취소하면 저장이 끝난 뒤 바로 뺀다', (tester) async {
    final fake = await pump(tester);

    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.bookmark_border_rounded), findsOneWidget);

    fake.sentenceGate.complete(saved);
    await tester.pumpAndSettle();
    expect(fake.sentenceCalls, 1);
    expect(fake.deletedSentences, [1]);
    expect(find.byIcon(Icons.bookmark_border_rounded), findsOneWidget);
  });

  testWidgets('저장한 문장 북마크를 다시 누르면 단어장에서 뺀다', (tester) async {
    final fake = await pump(tester);

    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    fake.sentenceGate.complete(saved);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pumpAndSettle();

    expect(fake.deletedSentences, [1]);
    expect(find.text('단어장에서 뺐어요.'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark_border_rounded), findsOneWidget);
  });

  testWidgets('저장한 단어 체크를 다시 누르면 단어장에서 뺀다', (tester) async {
    final fake = await pump(tester);

    await tester.tap(find.byIcon(Icons.add));
    fake.wordGate.complete(savedWord);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.check_rounded));
    await tester.pumpAndSettle();

    expect(fake.deletedWords, [5]);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });

  testWidgets('이미 단어장에 있는 문장은 열 때부터 저장됨으로 보인다', (tester) async {
    final fake = _SlowVocabService()
      ..savedSentences = const [
        VocabSentence(id: 1, sentence: '你好', translation: '안녕', words: []),
      ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vocabServiceProvider.overrideWithValue(fake),
          authProvider.overrideWith(_LoggedInAuth.new),
        ],
        child: const MaterialApp(
          home: SentenceDetailScreen(sentence: analysis),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
    expect(find.byIcon(Icons.bookmark_border_rounded), findsNothing);
  });

  testWidgets('단어 저장은 응답을 기다리지 않고 바로 체크로 바뀐다', (tester) async {
    final fake = await pump(tester);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(fake.wordCalls, 1);

    fake.wordGate.complete(savedWord);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.text('단어장에 저장했어요.'), findsOneWidget);
  });

  testWidgets('단어를 저장 중에 여러 번 눌러도 요청은 하나씩, 마지막 상태만 반영한다', (tester) async {
    final fake = await pump(tester);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.check_rounded));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    fake.wordGate.complete(savedWord);
    await tester.pumpAndSettle();
    expect(fake.wordCalls, 1);
    expect(fake.deletedWords, isEmpty);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('저장 중에 다시 눌러 취소하면 저장이 끝난 뒤 바로 뺀다', (tester) async {
    final fake = await pump(tester);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.check_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.add), findsOneWidget);

    fake.wordGate.complete(savedWord);
    await tester.pumpAndSettle();
    expect(fake.wordCalls, 1);
    expect(fake.deletedWords, [5]);
    expect(find.byIcon(Icons.add), findsOneWidget);
    expect(find.text('단어장에서 뺐어요.'), findsOneWidget);
  });

  testWidgets('단어 빼기는 바로 반영하고, 실패하면 체크로 되돌린다', (tester) async {
    final fake = await pump(tester);
    await tester.tap(find.byIcon(Icons.add));
    fake.wordGate.complete(savedWord);
    await tester.pumpAndSettle();

    final gate = fake.deleteWordGate = Completer<void>();
    await tester.tap(find.byIcon(Icons.check_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.add), findsOneWidget);

    gate.completeError(StateError('network'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.text('문제가 생겼어요. 잠시 후 다시 시도해 주세요.'), findsOneWidget);
  });

  testWidgets('문장 빼기는 바로 반영하고, 실패하면 저장됨으로 되돌린다', (tester) async {
    final fake = await pump(tester);
    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    fake.sentenceGate.complete(saved);
    await tester.pumpAndSettle();

    final gate = fake.deleteSentenceGate = Completer<void>();
    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.bookmark_border_rounded), findsOneWidget);

    gate.completeError(StateError('network'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
    expect(fake.deletedSentences, isEmpty);
  });

  testWidgets('문장 저장이 실패하면 안내하고 저장 전으로 되돌린다', (tester) async {
    final fake = await pump(tester);
    final button = find.byIcon(Icons.bookmark_border_rounded);

    await tester.tap(button);
    await tester.pump();
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
    fake.sentenceGate.completeError(
      DioException(
        requestOptions: RequestOptions(path: '/vocab/sentences'),
        response: Response(
          requestOptions: RequestOptions(path: '/vocab/sentences'),
          statusCode: 404,
        ),
        type: DioExceptionType.badResponse,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('분석한 지 오래돼서 저장할 수 없어요. 다시 분석해 주세요.'), findsOneWidget);
    expect(find.text('문장을 단어장에 저장했어요.'), findsNothing);
    expect(find.byIcon(Icons.bookmark_rounded), findsNothing);

    await tester.tap(button);
    await tester.pump();
    expect(fake.sentenceCalls, 2);
  });

  testWidgets('단어 저장이 실패하면 안내하고 + 로 되돌린다', (tester) async {
    final fake = await pump(tester);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    fake.wordGate.completeError(StateError('db closed'));
    await tester.pumpAndSettle();

    expect(find.text('저장하지 못했어요. 잠시 후 다시 시도해 주세요.'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNothing);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(fake.wordCalls, 2);
  });

  testWidgets('단어장에서 연 문장은 북마크를 끈 채로 나가면 단어장에서 뺀다', (tester) async {
    final fake = _SlowVocabService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vocabServiceProvider.overrideWithValue(fake),
          authProvider.overrideWith(_LoggedInAuth.new),
        ],
        child: MaterialApp(
          home: SentenceDetailScreen(
            sentence: const VocabSentence(
              id: 7,
              sentence: '你好',
              translation: '안녕',
              words: [],
            ).toAnalysis(),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.bookmark_border_rounded), findsNothing);
    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pump();
    expect(fake.sentenceCalls, 0);
    expect(find.byIcon(Icons.bookmark_border_rounded), findsOneWidget);
    expect(fake.deletedSentences, isEmpty);

    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(fake.deletedSentences, [7]);
  });

  testWidgets('단어장에서 연 문장을 다시 저장해 두고 나가면 지우지 않는다', (tester) async {
    final fake = _SlowVocabService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vocabServiceProvider.overrideWithValue(fake),
          authProvider.overrideWith(_LoggedInAuth.new),
        ],
        child: MaterialApp(
          home: SentenceDetailScreen(
            sentence: const VocabSentence(
              id: 7,
              sentence: '你好',
              translation: '안녕',
              words: [],
            ).toAnalysis(),
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    expect(fake.deletedSentences, isEmpty);
  });
}
