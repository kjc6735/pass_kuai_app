library;

const srsMaxLevel = 5;
const srsIntervalDays = [0, 1, 3, 7, 14, 30];
const srsLapseDrop = 2;

class SrsResult {
  const SrsResult({required this.level, required this.nextReviewAt});

  final int level;
  final DateTime nextReviewAt;
}

SrsResult reviewWord({
  required int level,
  required bool correct,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  if (!correct) {
    return SrsResult(
      level: (level - srsLapseDrop).clamp(0, srsMaxLevel),
      nextReviewAt: today.add(const Duration(days: 1)),
    );
  }

  final next = (level + 1).clamp(0, srsMaxLevel);
  final days = srsIntervalDays[next];
  return SrsResult(
    level: next,
    nextReviewAt: today.add(Duration(days: days)),
  );
}

bool isDue(DateTime? nextReviewAt, DateTime now) =>
    nextReviewAt == null || !nextReviewAt.isAfter(now);
