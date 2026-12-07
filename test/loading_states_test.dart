import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/review.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/provider/analyze_repository_provider.dart';
import 'package:pass_kuai/provider/study_service_provider.dart';
import 'package:pass_kuai/provider/vocab_service_provider.dart';
import 'package:pass_kuai/repository/analyze_repository.dart';
import 'package:pass_kuai/screens/analyze/analyze_home_screen.dart';
import 'package:pass_kuai/screens/study/study_screen.dart';
import 'package:pass_kuai/service/study_service.dart';
import 'package:pass_kuai/service/vocab_service.dart';

class _FakeAnalyzeRepository extends Fake implements AnalyzeRepository {
  final requests = <Completer<AnalyzeResult>>[];

  @override
  Future<AnalyzeResult> analyzeSentence({required String sentence}) {
    final gate = Completer<AnalyzeResult>();
    requests.add(gate);
    return gate.future;
  }
}

class _FakeStudyService extends Fake implements StudyService {
  Completer<StudySession<VocabWord>>? startGate;
  Completer<StudySession<VocabSentence>>? sentenceGate;
  int recordCalls = 0;
  final sentenceRecords = <(int, bool)>[];
  bool recordFails = false;

  @override
  Future<StudySession<VocabWord>> start() => startGate!.future;

  @override
  Future<StudySession<VocabSentence>> startSentences() => sentenceGate!.future;

  final dictationRecords = <(int, bool, bool)>[];

  @override
  Future<StudySession<VocabSentence>> startDictation({bool retry = false}) =>
      sentenceGate!.future;

  @override
  Future<void> recordDictation(
    int sentenceId, {
    required bool correct,
    bool retry = false,
  }) async {
    dictationRecords.add((sentenceId, correct, retry));
  }

  @override
  Future<void> recordSentence(int sentenceId, {required bool correct}) async {
    sentenceRecords.add((sentenceId, correct));
  }

  @override
  Future<void> record(int wordId, {required bool correct}) async {
    recordCalls++;
    if (recordFails) throw StateError('network');
  }
}

class _EmptyVocabService extends Fake implements VocabService {
  @override
  Future<List<VocabWord>> fetchWords() async => const [];

  @override
  Future<List<VocabSentence>> fetchSentences() async => const [];
}

AnalyzeResult _result(String sentence) => AnalyzeResult(
  sentences: [
    SentenceAnalysis(sentence: sentence, translation: '뜻 $sentence', words: []),
  ],
);

const _word = VocabWord(id: 1, text: '你', pinyin: 'nǐ', meaning: '너');

const _sentence = VocabSentence(
  id: 9,
  sentence: '我想喝咖啡',
  translation: '나는 커피를 마시고 싶다',
  pinyin: 'wǒ xiǎng hē kāfēi',
  words: [
    WordAnalysis(text: '我', pinyin: 'wǒ', meaning: '나', syllables: []),
    WordAnalysis(text: '想', pinyin: 'xiǎng', meaning: '~하고 싶다', syllables: []),
    WordAnalysis(text: '喝', pinyin: 'hē', meaning: '마시다', syllables: []),
    WordAnalysis(text: '咖啡', pinyin: 'kāfēi', meaning: '커피', syllables: []),
  ],
);

void main() {
  group('문장 분석 화면', () {
    Future<_FakeAnalyzeRepository> pump(WidgetTester tester) async {
      final repo = _FakeAnalyzeRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            analyzeRepositoryProvider.overrideWithValue(repo),
            dueCountProvider.overrideWith((ref) async => 0),
          ],
          child: const MaterialApp(home: AnalyzeHomeScreen()),
        ),
      );
      return repo;
    }

    Future<void> analyze(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      await tester.ensureVisible(find.text('분석하기'));
      await tester.tap(find.text('분석하기'));
      await tester.pump();
    }

    testWidgets('분석하는 동안 이전 결과 대신 분석 중 화면을 보여 준다', (tester) async {
      final repo = await pump(tester);

      await analyze(tester, '你好');
      repo.requests.last.complete(_result('你好'));
      await tester.pump();
      expect(find.text('你好'), findsWidgets);
      expect(find.text('뜻 你好'), findsOneWidget);

      await analyze(tester, '谢谢');
      expect(find.text('분석 중'), findsOneWidget);
      expect(find.text('뜻 你好'), findsNothing);

      repo.requests.last.complete(_result('谢谢'));
      await tester.pump();
      expect(find.text('분석 중'), findsNothing);
      expect(find.text('뜻 谢谢'), findsOneWidget);
    });

    testWidgets('분석이 실패하면 안내하고 이전 결과를 다시 보여 준다', (tester) async {
      final repo = await pump(tester);

      await analyze(tester, '你好');
      repo.requests.last.complete(_result('你好'));
      await tester.pump();

      await analyze(tester, '谢谢');
      repo.requests.last.completeError(StateError('network'));
      await tester.pump();

      expect(find.text('분석 중'), findsNothing);
      expect(find.text('뜻 你好'), findsOneWidget);
      expect(find.text('문제가 생겼어요. 잠시 후 다시 시도해 주세요.'), findsOneWidget);
    });
  });

  group('복습 화면', () {
    Future<_FakeStudyService> pump(WidgetTester tester) async {
      final study = _FakeStudyService();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studyServiceProvider.overrideWithValue(study),
            reviewSummaryProvider.overrideWith(
              (ref) async => const ReviewSummary(
                word: ReviewCount(due: 1, total: 1),
                sentence: ReviewCount(due: 1, total: 1),
                dictation: ReviewCount(due: 1, total: 1),
              ),
            ),
            vocabServiceProvider.overrideWithValue(_EmptyVocabService()),
          ],
          child: const MaterialApp(home: StudyScreen()),
        ),
      );
      await tester.pump();
      return study;
    }

    testWidgets('복습을 불러오는 동안 시작 버튼에 스피너를 보여 준다', (tester) async {
      final study = await pump(tester);
      study.startGate = Completer();

      await tester.tap(find.text('단어 카드'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      study.startGate!.complete(StudySession(const [_word]));
      await tester.pumpAndSettle();
      expect(find.text('뜻 보기'), findsOneWidget);
    });

    testWidgets('복습을 불러오지 못하면 안내하고 다시 누를 수 있다', (tester) async {
      final study = await pump(tester);
      study.startGate = Completer();

      await tester.tap(find.text('단어 카드'));
      await tester.pump();
      study.startGate!.completeError(StateError('network'));
      await tester.pumpAndSettle();

      expect(find.text('복습할 단어를 불러오지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('단어 카드'), findsOneWidget);
    });

    testWidgets('복습 기록이 실패하면 한 번 더 시도하고, 그래도 안 되면 알린다', (tester) async {
      final study = await pump(tester);
      study.startGate = Completer()..complete(StudySession(const [_word]));
      study.recordFails = true;

      await tester.tap(find.text('단어 카드'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('뜻 보기'));
      await tester.pump();
      await tester.tap(find.text('알았어요'));
      await tester.pumpAndSettle();

      expect(study.recordCalls, 2);
      expect(
        find.text("'你' 복습 기록을 저장하지 못했어요. 이 단어는 다음에 다시 나와요."),
        findsOneWidget,
      );
    });

    testWidgets('문장 카드는 단어를 힌트로 펼치고, 뜻을 본 뒤 알았는지 기록한다', (tester) async {
      final study = await pump(tester);
      study.sentenceGate = Completer()
        ..complete(StudySession(const [_sentence]));

      await tester.tap(find.text('문장 카드'));
      await tester.pumpAndSettle();
      expect(find.text('我想喝咖啡'), findsOneWidget);
      expect(find.text('나는 커피를 마시고 싶다'), findsNothing);
      expect(find.text('커피'), findsNothing);

      await tester.tap(find.text('단어 보기'));
      await tester.pump();
      expect(find.text('커피'), findsOneWidget);
      expect(find.text('마시다'), findsOneWidget);

      await tester.tap(find.text('뜻 보기'));
      await tester.pump();
      expect(find.text('나는 커피를 마시고 싶다'), findsOneWidget);
      expect(find.text('wǒ xiǎng hē kāfēi'), findsOneWidget);

      await tester.tap(find.text('몰랐어요'));
      await tester.pumpAndSettle();
      expect(study.sentenceRecords, [(9, false)]);
      expect(find.text('오늘 복습 끝!'), findsOneWidget);
      expect(find.textContaining('몰랐던 문장 1개'), findsOneWidget);
    });

    testWidgets('받아쓰기는 처음 답만 기록하고, 다시 써 보기는 연습으로 둔다', (tester) async {
      final study = await pump(tester);
      study.sentenceGate = Completer()
        ..complete(StudySession(const [_sentence]));

      await tester.tap(find.text('받아쓰기'));
      await tester.pumpAndSettle();
      expect(find.text('나는 커피를 마시고 싶다'), findsOneWidget);
      expect(find.text('我想喝咖啡'), findsNothing);

      await tester.enterText(find.byType(TextField), '我想和咖啡');
      await tester.pump();
      await tester.tap(find.text('채점하기'));
      await tester.pumpAndSettle();

      expect(find.text('한 글자만 고치면 돼요'), findsOneWidget);
      expect(find.text('4/5'), findsOneWidget);
      expect(find.text('마시다'), findsOneWidget);
      expect(find.text('내가 쓴 글자: 和'), findsOneWidget);
      expect(study.dictationRecords, [(9, false, false)]);

      await tester.tap(find.text('다시 써 보기'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '我想喝咖啡。');
      await tester.pump();
      await tester.tap(find.text('채점하기'));
      await tester.pumpAndSettle();

      expect(find.text('이번엔 맞았어요!'), findsOneWidget);
      expect(study.dictationRecords, [(9, false, false)]);

      await tester.tap(find.text('다음 문장'));
      await tester.pumpAndSettle();
      expect(find.text('오늘 복습 끝!'), findsOneWidget);
      expect(find.textContaining('틀린 문장 1개'), findsOneWidget);
    });
  });
}
