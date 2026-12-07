enum ReviewMode {
  word('word'),
  sentence('sentence'),
  dictation('dictation'),
  retry('retry');

  const ReviewMode(this.api);

  final String api;
}

class ReviewCount {
  final int due;
  final int total;

  const ReviewCount({this.due = 0, this.total = 0});

  factory ReviewCount.fromJson(Object? json) {
    final map = json is Map<String, dynamic> ? json : const <String, dynamic>{};
    return ReviewCount(
      due: (map['due'] as num? ?? 0).toInt(),
      total: (map['total'] as num? ?? 0).toInt(),
    );
  }
}

class ReviewSummary {
  final ReviewCount word;
  final ReviewCount sentence;
  final ReviewCount dictation;
  final ReviewCount retry;

  const ReviewSummary({
    this.word = const ReviewCount(),
    this.sentence = const ReviewCount(),
    this.dictation = const ReviewCount(),
    this.retry = const ReviewCount(),
  });

  factory ReviewSummary.fromJson(Map<String, dynamic> json) {
    return ReviewSummary(
      word: ReviewCount.fromJson(json['word']),
      sentence: ReviewCount.fromJson(json['sentence']),
      dictation: ReviewCount.fromJson(json['dictation']),
      retry: ReviewCount.fromJson(json['retry']),
    );
  }

  int get cardDue => word.due + sentence.due;
}
