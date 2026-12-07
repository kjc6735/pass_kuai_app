import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/dictation_grade.dart';

WordAnalysis _w(String text, String meaning) =>
    WordAnalysis(text: text, pinyin: '', meaning: meaning, syllables: const []);

final _words = [
  _w('我', '나'),
  _w('想', '~하고 싶다'),
  _w('喝', '마시다'),
  _w('一杯', '한 잔'),
  _w('咖啡', '커피'),
];

void main() {
  test('띄어쓰기와 문장부호는 무시하고 완전히 같으면 정답', () {
    final g = DictationGrade.of('我想喝一杯咖啡。', ' 我想 喝一杯咖啡! ', words: _words);

    expect(g.correct, isTrue);
    expect(g.written, 7);
    expect(g.total, 7);
    expect(g.wrongWords, isEmpty);
  });

  test('한 글자를 바꿔 쓰면 그 글자와 단어, 바꿔 쓴 글자를 알려 준다', () {
    final g = DictationGrade.of('我想喝一杯咖啡', '我想和一杯咖啡', words: _words);

    expect(g.correct, isFalse);
    expect(g.written, 6);
    expect(g.differences, 1);
    expect(
      [
        for (final c in g.answer)
          if (!c.ok) c.char,
      ],
      ['喝'],
    );
    expect(
      [
        for (final c in g.input)
          if (!c.ok) c.char,
      ],
      ['和'],
    );
    expect(g.wrongWords.single.word.text, '喝');
    expect(g.wrongWords.single.typedAs, '和');
  });

  test('빠뜨린 글자는 빠졌다고 표시한다', () {
    final g = DictationGrade.of('我想喝一杯咖啡', '我想一杯咖啡', words: _words);

    expect(g.correct, isFalse);
    expect(g.wrongWords.single.word.text, '喝');
    expect(g.wrongWords.single.missing, isTrue);
    expect(g.wrongWords.single.typedAs, isNull);
  });

  test('정답 글자를 다 쓰고 더 쓴 글자가 있으면 틀린 것', () {
    final g = DictationGrade.of('我想喝咖啡', '我很想喝咖啡');

    expect(g.correct, isFalse);
    expect(g.written, g.total);
    expect(
      [
        for (final c in g.input)
          if (!c.ok) c.char,
      ],
      ['很'],
    );
    expect(g.differences, 1);
  });

  test('빈 입력은 모르겠어요로 보고, 틀린 단어는 세 개까지만', () {
    final g = DictationGrade.of('我想喝一杯咖啡', '', words: _words);

    expect(g.gaveUp, isTrue);
    expect(g.correct, isFalse);
    expect(g.written, 0);
    expect(g.wrongWords.map((w) => w.word.text), ['我', '想', '喝']);
  });

  test('단어 목록이 문장과 안 맞아도 채점은 된다', () {
    final g = DictationGrade.of('我想喝咖啡', '我想喝可乐', words: [_w('茶', '차')]);

    expect(g.correct, isFalse);
    expect(g.wrongWords, isEmpty);
  });

  test('글자는 다 맞고 순서만 바뀌면 순서가 바뀐 글자로 표시한다', () {
    final g = DictationGrade.of('您好', '好您');

    expect(g.correct, isFalse);
    expect(g.onlyOrder, isTrue);
    expect(g.written, 2);
    expect(g.differences, 0);
    expect(g.answer.where((c) => c.wrong), isEmpty);
    expect(g.input.where((c) => c.wrong), isEmpty);
    expect(g.answer.where((c) => c.moved).map((c) => c.char), ['您']);
    expect(g.input.where((c) => c.moved).map((c) => c.char), ['您']);
  });

  test('단어 순서가 바뀌면 옮겨진 단어의 글자만 순서가 바뀐 글자다', () {
    final g = DictationGrade.of(
      '我今天去公园',
      '今天我去公园',
      words: [_w('我', '나'), _w('今天', '오늘'), _w('去', '가다'), _w('公园', '공원')],
    );

    expect(g.onlyOrder, isTrue);
    expect(g.written, 6);
    expect(g.answer.where((c) => c.moved).map((c) => c.char), ['我']);
    expect(g.wrongWords, isEmpty);
  });

  test('순서가 바뀐 글자와 틀린 글자가 섞이면 둘 다 표시한다', () {
    final g = DictationGrade.of(
      '您好吗',
      '好您嘛',
      words: [_w('您', '당신'), _w('好', '좋다'), _w('吗', '의문')],
    );

    expect(g.onlyOrder, isFalse);
    expect(g.written, 2);
    expect(g.differences, 1);
    expect(g.answer.where((c) => c.moved).map((c) => c.char), ['您']);
    expect(g.answer.where((c) => c.wrong).map((c) => c.char), ['吗']);
    expect(g.wrongWords.single.word.text, '吗');
    expect(g.wrongWords.single.typedAs, '嘛');
  });

  test('같은 글자가 여러 번 나와도 남는 개수만큼만 순서가 바뀐 글자로 본다', () {
    final g = DictationGrade.of('天天', '天');

    expect(g.written, 1);
    expect(g.answer.where((c) => c.moved), isEmpty);
    expect(g.answer.where((c) => c.wrong), hasLength(1));
  });
}
