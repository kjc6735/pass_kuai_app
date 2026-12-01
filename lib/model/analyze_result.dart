import 'package:pass_kuai/model/vocab.dart';

class AnalyzeResult {
  final String? analysisId;
  final List<SentenceAnalysis> sentences;

  const AnalyzeResult({this.analysisId, required this.sentences});

  factory AnalyzeResult.fromJson(Map<String, dynamic> json) {
    final analysisId = json['analysisId'] as String?;
    final list = [
      for (final (i, e) in (json['sentences'] as List<dynamic>? ?? []).indexed)
        SentenceAnalysis.fromJson(
          e as Map<String, dynamic>,
          source: analysisId == null
              ? null
              : AnalysisSentenceSource(
                  analysisId: analysisId,
                  sentenceIndex: i,
                ),
        ),
    ];
    return AnalyzeResult(analysisId: analysisId, sentences: list);
  }
}

class SentenceAnalysis {
  final String sentence;
  final String translation;
  final List<WordAnalysis> words;
  final SentenceCorrection? correction;
  final List<String> notes;
  final SentenceSource? source;

  const SentenceAnalysis({
    required this.sentence,
    required this.translation,
    required this.words,
    this.correction,
    this.notes = const [],
    this.source,
  });

  factory SentenceAnalysis.fromJson(
    Map<String, dynamic> json, {
    SentenceSource? source,
  }) {
    final wordList = (json['words'] as List<dynamic>? ?? [])
        .map((e) => WordAnalysis.fromJson(e as Map<String, dynamic>))
        .toList();
    final correction = json['correction'];
    return SentenceAnalysis(
      sentence: json['sentence'] as String? ?? '',
      translation: json['translation'] as String? ?? '',
      words: wordList,
      correction: correction is Map<String, dynamic>
          ? SentenceCorrection.fromJson(correction)
          : null,
      notes: [
        for (final note in json['notes'] as List<dynamic>? ?? [])
          if (note is String && note.trim().isNotEmpty) note.trim(),
      ],
      source: source,
    );
  }

  String get pinyin => words.map((w) => w.pinyin).join(' ');
}

class SentenceCorrection {
  final String sentence;
  final String reason;
  final List<Syllable> syllables;

  const SentenceCorrection({
    required this.sentence,
    required this.reason,
    this.syllables = const [],
  });

  factory SentenceCorrection.fromJson(Map<String, dynamic> json) {
    return SentenceCorrection(
      sentence: json['sentence'] as String? ?? '',
      reason: json['reason'] as String? ?? '',
      syllables: (json['syllables'] as List<dynamic>? ?? [])
          .map((e) => Syllable.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class WordAnalysis {
  final String text;
  final String pinyin;
  final String meaning;
  final String? pos;
  final List<Syllable> syllables;

  const WordAnalysis({
    required this.text,
    required this.pinyin,
    required this.meaning,
    this.pos,
    required this.syllables,
  });

  factory WordAnalysis.fromJson(Map<String, dynamic> json) {
    final syl = (json['syllables'] as List<dynamic>? ?? [])
        .map((e) => Syllable.fromJson(e as Map<String, dynamic>))
        .toList();
    return WordAnalysis(
      text: json['text'] as String? ?? '',
      pinyin: json['pinyin'] as String? ?? '',
      meaning: json['meaning'] as String? ?? '',
      pos: json['pos'] as String?,
      syllables: syl,
    );
  }
}

class Syllable {
  final String hanzi;
  final String pinyin;
  final int tone;

  const Syllable({
    required this.hanzi,
    required this.pinyin,
    required this.tone,
  });

  factory Syllable.fromJson(Map<String, dynamic> json) {
    return Syllable(
      hanzi: json['hanzi'] as String? ?? '',
      pinyin: json['pinyin'] as String? ?? '',
      tone: (json['tone'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'hanzi': hanzi,
    'pinyin': pinyin,
    'tone': tone,
  };
}
