import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/repository/review_repository.dart';

class StudySession {
  StudySession(List<VocabWord> words)
    : _queue = List.of(words),
      total = words.length;

  final List<VocabWord> _queue;
  final int total;
  int _known = 0;
  int _unknown = 0;

  VocabWord? get current => _queue.isEmpty ? null : _queue.first;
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

  Future<StudySession> start() async {
    return StudySession(await reviewRepository.fetchDueWords());
  }

  Future<int> fetchDueCount() => reviewRepository.fetchDueWordCount();

  Future<void> record(int wordId, {required bool correct}) =>
      reviewRepository.recordWord(wordId, known: correct);
}
