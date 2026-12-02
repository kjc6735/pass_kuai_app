import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/service/study_service.dart';
import 'package:pass_kuai/model/vocab.dart';

VocabWord _word(int id, String text) =>
    VocabWord(id: id, text: text, pinyin: 'p', meaning: '뜻');

void main() {
  test('몰랐던 카드도 이번 복습에서 빠지고, 몰랐던 수를 따로 센다', () {
    final session = StudySession([_word(1, '你'), _word(2, '好')]);

    session.answer(correct: false);
    expect(session.current!.text, '好');
    expect(session.unknown, 1);

    session.answer(correct: true);
    expect(session.isDone, isTrue);
    expect(session.finished, 2);
    expect(session.known, 1);
    expect(session.unknown, 1);
    expect(session.total, 2);
  });
}
