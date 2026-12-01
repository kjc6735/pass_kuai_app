import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/database/database.dart';
import 'package:pass_kuai/mapper/word_mapper.dart';
import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/repository/saved_sentence_repository.dart';
import 'package:pass_kuai/repository/saved_word_repository.dart';
import 'package:pass_kuai/repository/sentence_repository.dart';
import 'package:pass_kuai/repository/sentence_word_repository.dart';
import 'package:pass_kuai/repository/word_repository.dart';
import 'package:pass_kuai/service/sentence_service.dart';

void main() {
  late AppDatabase db;
  late SentenceRepository sentenceRepo;
  late WordRepository wordRepo;
  late SentenceWordRepository sentenceWordRepo;
  late SavedWordRepository savedWordRepo;
  late SavedSentenceRepository savedSentenceRepo;
  late SentenceService sentenceService;

  SentenceAnalysis analysis(
    String sentence,
    String translation,
    List<List<String>> words,
  ) {
    return SentenceAnalysis(
      sentence: sentence,
      translation: translation,
      words: [
        for (final w in words)
          WordAnalysis(
            text: w[0],
            pinyin: w[1],
            meaning: w[2],
            syllables: const [],
          ),
      ],
    );
  }

  Future<void> saveSentence(SentenceAnalysis a) async {
    final id = await sentenceService.createSentence(a);
    await savedSentenceRepo.save(id);
  }

  Future<void> saveWord(WordAnalysis w) async {
    final id = await wordRepo.insertIfAbsent(w.toCompanion());
    await savedWordRepo.save(id);
  }

  Future<int> mappingCount(int sentenceId) async {
    final rows = await (db.select(
      db.sentenceWords,
    )..where((t) => t.sentenceId.equals(sentenceId))).get();
    return rows.length;
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    sentenceRepo = SentenceRepository(database: db);
    wordRepo = WordRepository(database: db);
    sentenceWordRepo = SentenceWordRepository(database: db);
    savedWordRepo = SavedWordRepository(database: db);
    savedSentenceRepo = SavedSentenceRepository(database: db);
    sentenceService = SentenceService(
      database: db,
      sentenceRepository: sentenceRepo,
      wordRepository: wordRepo,
      sentenceWordRepository: sentenceWordRepo,
    );
  });

  tearDown(() async => db.close());

  test('FK가 켜져 있다 (cascade 동작 전제)', () async {
    final row = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(row.data.values.first, 1);
  });

  test('cleanup: 저장 안 한 검색데이터만 삭제되고 저장본은 살아남는다', () async {
    await saveSentence(
      analysis('你好', '안녕', [
        ['你', 'nǐ', '너'],
        ['好', 'hǎo', '좋다'],
      ]),
    );
    await sentenceService.createSentence(
      analysis('再见', '잘가', [
        ['再', 'zài', '다시'],
        ['见', 'jiàn', '보다'],
      ]),
    );

    await sentenceService.cleanupSearchData();

    final sentences = await db.select(db.sentences).get();
    final sentenceTexts = sentences.map((s) => s.sentence).toSet();
    expect(sentenceTexts, contains('你好'));
    expect(sentenceTexts, isNot(contains('再见')));

    final savedId = sentences.firstWhere((s) => s.sentence == '你好').id;
    expect(await mappingCount(savedId), 2);

    final wordTexts = (await db.select(db.words).get())
        .map((w) => w.word)
        .toSet();
    expect(wordTexts, containsAll(['你', '好']));
    expect(wordTexts, isNot(contains('再')));
    expect(wordTexts, isNot(contains('见')));
  });

  test('개별 저장한 단어는 cleanup에서 보호된다', () async {
    await saveWord(
      WordAnalysis(
        text: '謝謝',
        pinyin: 'xièxie',
        meaning: '고마워',
        syllables: const [],
      ),
    );

    await sentenceService.cleanupSearchData();

    final wordTexts = (await db.select(db.words).get())
        .map((w) => w.word)
        .toSet();
    expect(wordTexts, contains('謝謝'));
  });

  test('cascade: 검색 문장 삭제 시 매핑도 함께 삭제된다', () async {
    final id = await sentenceService.createSentence(
      analysis('谢谢', '고마워', [
        ['谢', 'xiè', '감사'],
      ]),
    );
    expect(await mappingCount(id), 1);

    await sentenceService.deleteSentence(id);
    expect(await mappingCount(id), 0);
  });

  test('저장된 문장은 FK 보호로 직접 삭제되지 않는다', () async {
    await saveSentence(
      analysis('你好', '안녕', [
        ['你', 'nǐ', '너'],
      ]),
    );
    final saved = (await savedSentenceRepo.findAllSentences()).first;

    expect(() => sentenceService.deleteSentence(saved.id), throwsA(anything));
  });

  test('sentences.sentence 유니크: 같은 원문을 직접 넣으면 DB가 막는다', () async {
    await sentenceRepo.insert(
      SentencesCompanion.insert(sentence: '你好', translation: 'a', pinyin: 'b'),
    );
    await expectLater(
      sentenceRepo.insert(
        SentencesCompanion.insert(
          sentence: '你好',
          translation: 'c',
          pinyin: 'd',
        ),
      ),
      throwsA(isA<SqliteException>()),
    );
  });
}
