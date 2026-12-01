import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/database/database.dart';
import 'package:pass_kuai/model/analyze_result.dart';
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
  Completer<StudySession>? startGate;
  int recordCalls = 0;
  bool recordFails = false;

  @override
  Future<StudySession> start() => startGate!.future;

  @override
  Future<void> record(int wordId, {required bool correct}) async {
    recordCalls++;
    if (recordFails) throw StateError('db closed');
  }
}

class _EmptyVocabService extends Fake implements VocabService {
  @override
  Future<List<VocabWord>> fetchWords() async => const [];
}

AnalyzeResult _result(String sentence) => AnalyzeResult(
  sentences: [
    SentenceAnalysis(sentence: sentence, translation: '뜻 $sentence', words: []),
  ],
);

const _word = Word(
  id: 1,
  word: '你',
  translation: '너',
  pinyin: 'nǐ',
  syllables: [],
);

void main() {
  group('문장 분석 화면', () {
    Future<_FakeAnalyzeRepository> pump(WidgetTester tester) async {
      final repo = _FakeAnalyzeRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            analyzeRepositoryProvider.overrideWithValue(repo),
            dueCountProvider.overrideWith((ref) => Stream.value(0)),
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
            dueCountProvider.overrideWith((ref) => Stream.value(1)),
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

      await tester.tap(find.text('복습 시작'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      study.startGate!.complete(StudySession(const [_word]));
      await tester.pumpAndSettle();
      expect(find.text('뜻 보기'), findsOneWidget);
    });

    testWidgets('복습을 불러오지 못하면 안내하고 다시 누를 수 있다', (tester) async {
      final study = await pump(tester);
      study.startGate = Completer();

      await tester.tap(find.text('복습 시작'));
      await tester.pump();
      study.startGate!.completeError(StateError('db closed'));
      await tester.pumpAndSettle();

      expect(find.text('복습할 단어를 불러오지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('복습 시작'), findsOneWidget);
    });

    testWidgets('복습 기록이 실패하면 한 번 더 시도하고, 그래도 안 되면 알린다', (tester) async {
      final study = await pump(tester);
      study.startGate = Completer()
        ..complete(StudySession(const [_word]));
      study.recordFails = true;

      await tester.tap(find.text('복습 시작'));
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
  });
}
