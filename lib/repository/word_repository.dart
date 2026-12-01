import 'package:drift/drift.dart';
import 'package:pass_kuai/database/database.dart';

class WordRepository {
  final AppDatabase database;
  late final $WordsTable table;

  WordRepository({required this.database}) {
    table = database.words;
  }

  Future<Word?> findById(int wordId) {
    return (database.select(
      table,
    )..where((word) => word.id.equals(wordId))).getSingleOrNull();
  }

  Future<int?> findIdByKey({
    required String word,
    required String pinyin,
    required String translation,
  }) async {
    final existing =
        await (database.select(table)..where(
              (w) =>
                  w.word.equals(word) &
                  w.pinyin.equals(pinyin) &
                  w.translation.equals(translation),
            ))
            .getSingleOrNull();
    return existing?.id;
  }

  Future<int> insertIfAbsent(WordsCompanion word) async {
    final existingId = await findIdByKey(
      word: word.word.value,
      pinyin: word.pinyin.value,
      translation: word.translation.value,
    );
    if (existingId != null) return existingId;

    return database.into(table).insert(word);
  }
}
