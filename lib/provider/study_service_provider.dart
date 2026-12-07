import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/model/review.dart';
import 'package:pass_kuai/provider/auth_provider.dart';
import 'package:pass_kuai/provider/review_repository_provider.dart';
import 'package:pass_kuai/provider/saved_sentences_provider.dart';
import 'package:pass_kuai/provider/saved_words_provider.dart';
import 'package:pass_kuai/provider/today_provider.dart';
import 'package:pass_kuai/service/study_service.dart';

final studyServiceProvider = Provider<StudyService>((ref) {
  return StudyService(reviewRepository: ref.watch(reviewRepositoryProvider));
});

final reviewSummaryProvider = FutureProvider.autoDispose<ReviewSummary>((
  ref,
) async {
  ref.watch(todayProvider);
  final userId = ref.watch(authProvider.select((a) => a.valueOrNull?.id));
  if (userId == null) return const ReviewSummary();
  try {
    await Future.wait([
      ref.watch(savedWordsProvider.future),
      ref.watch(savedSentencesProvider.future),
    ]);
  } catch (_) {}
  return ref.watch(studyServiceProvider).fetchSummary();
});

final dueCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final summary = await ref.watch(reviewSummaryProvider.future);
  return summary.cardDue;
});
