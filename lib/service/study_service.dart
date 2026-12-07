import 'package:pass_kuai/model/review.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/repository/review_repository.dart';

class StudySession<T> {
  StudySession(List<T> items) : _queue = List.of(items), total = items.length;

  final List<T> _queue;
  final int total;
  int _known = 0;
  int _unknown = 0;

  T? get current => _queue.isEmpty ? null : _queue.first;
  bool get isDone => _queue.isEmpty;
  int get finished => _known + _unknown;
  int get known => _known;
  int get unknown => _unknown;

  void answer({required bool correct}) {
    if (_queue.isEmpty) return;
    _queue.removeAt(0);
    if (correct) {
      _known++;
    } else {
      _unknown++;
    }
  }
}

class StudyService {
  StudyService({required this.reviewRepository});

  final ReviewRepository reviewRepository;

  Future<ReviewSummary> fetchSummary() => reviewRepository.fetchSummary();

  Future<StudySession<VocabWord>> start() async {
    return StudySession(await reviewRepository.fetchDueWords());
  }

  Future<StudySession<VocabSentence>> startSentences() async {
    return StudySession(await reviewRepository.fetchDueSentences());
  }

  Future<StudySession<VocabSentence>> startDictation({
    bool retry = false,
  }) async {
    return StudySession(await reviewRepository.fetchDueDictation(retry: retry));
  }

  Future<void> record(int wordId, {required bool correct}) =>
      reviewRepository.recordWord(wordId, known: correct);

  Future<void> recordSentence(int sentenceId, {required bool correct}) =>
      reviewRepository.recordSentenceCard(sentenceId, known: correct);

  Future<void> recordDictation(
    int sentenceId, {
    required bool correct,
    bool retry = false,
  }) => reviewRepository.recordDictation(
    sentenceId,
    correct: correct,
    retry: retry,
  );
}
