import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/components/sentence_feedback.dart';
import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/correction_diff.dart';

const _correction = SentenceCorrection(
  sentence: '我吃饭了。',
  reason: '밥을 다 먹었다는 뜻이라 了가 필요해요.',
  syllables: [
    Syllable(hanzi: '我', pinyin: 'wǒ', tone: 3),
    Syllable(hanzi: '吃', pinyin: 'chī', tone: 1),
    Syllable(hanzi: '饭', pinyin: 'fàn', tone: 4),
    Syllable(hanzi: '了', pinyin: 'le', tone: 0),
  ],
);

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  group('SentenceAnalysis.fromJson', () {
    test('교정과 설명을 읽는다', () {
      final s = SentenceAnalysis.fromJson({
        'sentence': '我吃饭',
        'translation': '밥 먹었어요',
        'words': [],
        'correction': {
          'sentence': '我吃饭了',
          'reason': '이유',
          'syllables': [
            {'hanzi': '了', 'pinyin': 'le', 'tone': 0},
          ],
        },
        'notes': [' 첫 설명 ', '', '둘째 설명'],
      });

      expect(s.correction?.sentence, '我吃饭了');
      expect(s.correction?.reason, '이유');
      expect(s.correction?.syllables.single.pinyin, 'le');
      expect(s.notes, ['첫 설명', '둘째 설명']);
    });

    test('예전 응답처럼 교정과 설명이 없어도 읽는다', () {
      final s = SentenceAnalysis.fromJson({
        'sentence': '你好',
        'translation': '안녕',
        'words': [],
      });

      expect(s.correction, isNull);
      expect(s.notes, isEmpty);
    });

    test('교정에 음절이 없으면 빈 목록이다', () {
      final s = SentenceAnalysis.fromJson({
        'sentence': '他比我很高',
        'translation': '',
        'words': [],
        'correction': {'sentence': '他比我高', 'reason': '이유'},
      });

      expect(s.correction?.syllables, isEmpty);
    });
  });

  group('changedSyllableIndexes', () {
    test('원문에 없던 글자를 찾는다', () {
      expect(changedSyllableIndexes('我吃饭。', ['我', '吃', '饭', '了']), {3});
    });

    test('바뀐 글자를 찾는다', () {
      expect(changedSyllableIndexes('这个电影', ['这', '部', '电', '影']), {1});
    });

    test('빠지기만 했으면 표시할 글자가 없다', () {
      expect(changedSyllableIndexes('他比我很高。', ['他', '比', '我', '高']), isEmpty);
    });

    test('어순이 바뀌면 옮겨진 글자를 표시한다', () {
      expect(
        changedSyllableIndexes('我喜欢吃饭在家', ['我', '喜', '欢', '在', '家', '吃', '饭']),
        hasLength(2),
      );
    });

    test('문장부호와 공백은 비교하지 않는다', () {
      expect(changedSyllableIndexes('我 吃饭了！', ['我', '吃', '饭', '了']), isEmpty);
    });
  });

  group('CorrectionCard', () {
    testWidgets('고친 문장, 병음, 이유, 밑줄 안내를 보여 준다', (tester) async {
      await tester.pumpWidget(
        _wrap(
          CorrectionCard(
            original: '我吃饭。',
            correction: _correction,
            onListen: () {},
          ),
        ),
      );

      expect(find.text('이렇게 말하면 자연스러워요'), findsOneWidget);
      expect(find.text('le'), findsOneWidget);
      expect(find.text('了'), findsOneWidget);
      expect(find.text(_correction.reason), findsOneWidget);
      expect(find.text('밑줄 친 글자가 고친 부분이에요.'), findsOneWidget);
    });

    testWidgets('음절이 없으면 고친 문장을 글자로 보여 준다', (tester) async {
      await tester.pumpWidget(
        _wrap(
          CorrectionCard(
            original: '他比我很高',
            correction: const SentenceCorrection(
              sentence: '他比我高',
              reason: '이유',
            ),
            onListen: () {},
          ),
        ),
      );

      expect(find.text('他比我高'), findsOneWidget);
      expect(find.text('밑줄 친 글자가 고친 부분이에요.'), findsNothing);
    });

    testWidgets('듣기 버튼이 고친 문장용으로 동작한다', (tester) async {
      var listened = 0;
      await tester.pumpWidget(
        _wrap(
          CorrectionCard(
            original: '我吃饭。',
            correction: _correction,
            onListen: () => listened++,
          ),
        ),
      );

      await tester.tap(find.byTooltip('고친 문장 듣기'));

      expect(listened, 1);
    });
  });

  testWidgets('SentenceNotes는 설명을 모두 보여 준다', (tester) async {
    await tester.pumpWidget(
      _wrap(const SentenceNotes(notes: ['첫 설명', '둘째 설명'])),
    );

    expect(find.text('설명'), findsOneWidget);
    expect(find.text('첫 설명'), findsOneWidget);
    expect(find.text('둘째 설명'), findsOneWidget);
  });
}
