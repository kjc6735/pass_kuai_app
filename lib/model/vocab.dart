import 'package:pass_kuai/model/analyze_result.dart';

sealed class SentenceSource {
  const SentenceSource();
}

class AnalysisSentenceSource extends SentenceSource {
  final String analysisId;
  final int sentenceIndex;

  const AnalysisSentenceSource({
    required this.analysisId,
    required this.sentenceIndex,
  });
}

class SavedSentenceSource extends SentenceSource {
  final int sentenceId;

  const SavedSentenceSource({required this.sentenceId});
}

class VocabWord {
  final int id;
  final String text;
  final String pinyin;
  final String meaning;
  final String? pos;
  final List<Syllable> syllables;
  final String? sourceSentence;

  const VocabWord({
    required this.id,
    required this.text,
    required this.pinyin,
    required this.meaning,
    this.pos,
    this.syllables = const [],
    this.sourceSentence,
  });

  factory VocabWord.fromJson(Map<String, dynamic> json) {
    return VocabWord(
      id: (json['id'] as num).toInt(),
      text: json['text'] as String? ?? '',
      pinyin: json['pinyin'] as String? ?? '',
      meaning: json['meaning'] as String? ?? '',
      pos: json['pos'] as String?,
      syllables: _syllables(json['syllables']),
      sourceSentence: json['sourceSentence'] as String?,
    );
  }

  WordAnalysis toAnalysis() => WordAnalysis(
    text: text,
    pinyin: pinyin,
    meaning: meaning,
    pos: pos,
    syllables: syllables,
  );
}

class VocabSentence {
  final int id;
  final String sentence;
  final String translation;
  final String pinyin;
  final List<WordAnalysis> words;
  final List<String> notes;

  const VocabSentence({
    required this.id,
    required this.sentence,
    required this.translation,
    required this.words,
    this.pinyin = '',
    this.notes = const [],
  });

  factory VocabSentence.fromJson(Map<String, dynamic> json) {
    final rows = [
      for (final w in json['words'] as List<dynamic>? ?? [])
        w as Map<String, dynamic>,
    ]..sort((a, b) => _position(a).compareTo(_position(b)));
    return VocabSentence(
      id: (json['id'] as num).toInt(),
      sentence: json['sentence'] as String? ?? '',
      translation: json['translation'] as String? ?? '',
      pinyin: json['pinyin'] as String? ?? '',
      words: [for (final w in rows) WordAnalysis.fromJson(w)],
      notes: [
        for (final note in json['notes'] as List<dynamic>? ?? [])
          if (note is String && note.trim().isNotEmpty) note.trim(),
      ],
    );
  }

  SentenceAnalysis toAnalysis() => SentenceAnalysis(
    sentence: sentence,
    translation: translation,
    words: words,
    notes: notes,
    source: SavedSentenceSource(sentenceId: id),
  );
}

class SaveWordResult {
  final VocabWord item;
  final bool created;

  const SaveWordResult({required this.item, required this.created});

  factory SaveWordResult.fromJson(Map<String, dynamic> json) {
    return SaveWordResult(
      item: VocabWord.fromJson(json['item'] as Map<String, dynamic>),
      created: json['created'] as bool? ?? false,
    );
  }
}

class SaveSentenceResult {
  final VocabSentence item;
  final bool created;
  final bool corrected;

  const SaveSentenceResult({
    required this.item,
    required this.created,
    required this.corrected,
  });

  factory SaveSentenceResult.fromJson(Map<String, dynamic> json) {
    return SaveSentenceResult(
      item: VocabSentence.fromJson(json['item'] as Map<String, dynamic>),
      created: json['created'] as bool? ?? false,
      corrected: json['corrected'] as bool? ?? false,
    );
  }
}

int _position(Map<String, dynamic> json) =>
    (json['position'] as num?)?.toInt() ?? 0;

List<Syllable> _syllables(Object? value) => [
  for (final s in value as List<dynamic>? ?? [])
    Syllable.fromJson(s as Map<String, dynamic>),
];
