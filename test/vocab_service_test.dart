import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/repository/vocab_repository.dart';
import 'package:pass_kuai/service/vocab_service.dart';

class _FakeVocabRepository extends Fake implements VocabRepository {
  final wordCalls = <(SentenceSource, int)>[];
  final sentenceCalls = <AnalysisSentenceSource>[];
  final deletedWords = <int>[];

  static const word = VocabWord(
    id: 11,
    text: '你',
    pinyin: 'nǐ',
    meaning: '너',
    syllables: [Syllable(hanzi: '你', pinyin: 'nǐ', tone: 3)],
  );

  @override
  Future<SaveWordResult> saveWord(SentenceSource source, int wordIndex) async {
    wordCalls.add((source, wordIndex));
    return const SaveWordResult(item: word, created: true);
  }

  @override
  Future<SaveSentenceResult> saveSentence(AnalysisSentenceSource source) async {
    sentenceCalls.add(source);
    return const SaveSentenceResult(
      item: VocabSentence(id: 3, sentence: '你好', translation: '안녕', words: []),
      created: true,
      corrected: false,
    );
  }

  @override
  Future<void> deleteWord(int id) async => deletedWords.add(id);
}

void main() {
  late _FakeVocabRepository repo;
  late VocabService vocab;

  const fromAnalysis = SentenceAnalysis(
    sentence: '你好',
    translation: '안녕',
    words: [],
    source: AnalysisSentenceSource(analysisId: 'a1', sentenceIndex: 2),
  );

  setUp(() {
    repo = _FakeVocabRepository();
    vocab = VocabService(vocabRepository: repo);
  });

  test('분석 결과의 단어는 분석 id와 번호로 서버에 저장한다', () async {
    expect((await vocab.saveWord(fromAnalysis, 1)).created, isTrue);

    final (source, index) = repo.wordCalls.single;
    expect(source, isA<AnalysisSentenceSource>());
    expect((source as AnalysisSentenceSource).analysisId, 'a1');
    expect(source.sentenceIndex, 2);
    expect(index, 1);
  });

  test('단어장 문장에서 저장하면 문장 id와 위치로 보낸다', () async {
    final saved = const VocabSentence(
      id: 9,
      sentence: '你好',
      translation: '안녕',
      words: [],
    ).toAnalysis();

    await vocab.saveWord(saved, 3);

    final (source, index) = repo.wordCalls.single;
    expect((source as SavedSentenceSource).sentenceId, 9);
    expect(index, 3);
  });

  test('출처가 없는 문장은 서버에 보내지 않고 막는다', () async {
    const noSource = SentenceAnalysis(
      sentence: '你',
      translation: '너',
      words: [],
    );

    await expectLater(
      vocab.saveWord(noSource, 0),
      throwsA(isA<VocabSourceMissingException>()),
    );
    await expectLater(
      vocab.saveSentence(noSource),
      throwsA(isA<VocabSourceMissingException>()),
    );
    expect(repo.wordCalls, isEmpty);
    expect(repo.sentenceCalls, isEmpty);
  });

  test('이미 단어장에 있는 문장은 다시 저장 요청을 보내지 않는다', () async {
    final saved = const VocabSentence(
      id: 9,
      sentence: '你好',
      translation: '안녕',
      words: [],
    ).toAnalysis();

    expect(await vocab.saveSentence(saved), isNull);
    expect(repo.sentenceCalls, isEmpty);
  });

  test('단어를 지우면 서버에 id로 삭제를 요청한다', () async {
    await vocab.deleteWord(_FakeVocabRepository.word);

    expect(repo.deletedWords, [11]);
  });

  group('모델 파싱', () {
    test('분석 응답의 문장마다 분석 id와 번호가 붙는다', () {
      final result = AnalyzeResult.fromJson({
        'analysisId': 'abc',
        'sentences': [
          {'sentence': '一', 'translation': '1', 'words': []},
          {'sentence': '二', 'translation': '2', 'words': []},
        ],
      });

      final second = result.sentences[1].source as AnalysisSentenceSource;
      expect(second.analysisId, 'abc');
      expect(second.sentenceIndex, 1);
    });

    test('서버 단어장 문장은 단어를 position 순서로 정렬한다', () {
      final s = VocabSentence.fromJson({
        'id': 5,
        'sentence': '你好',
        'translation': '안녕',
        'pinyin': 'nǐ hǎo',
        'notes': ['설명', ' '],
        'words': [
          {'position': 1, 'text': '好', 'pinyin': 'hǎo', 'meaning': '좋다'},
          {'position': 0, 'text': '你', 'pinyin': 'nǐ', 'meaning': '너'},
        ],
      });

      expect(s.words.map((w) => w.text), ['你', '好']);
      expect(s.toAnalysis().notes, ['설명']);
      expect((s.toAnalysis().source as SavedSentenceSource).sentenceId, 5);
    });
  });
}
