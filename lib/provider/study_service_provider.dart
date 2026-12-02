import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/provider/auth_provider.dart';
import 'package:pass_kuai/provider/review_repository_provider.dart';
import 'package:pass_kuai/provider/saved_words_provider.dart';
import 'package:pass_kuai/provider/today_provider.dart';
import 'package:pass_kuai/service/study_service.dart';

final studyServiceProvider = Provider<StudyService>((ref) {
  return StudyService(reviewRepository: ref.watch(reviewRepositoryProvider));
});

final dueCountProvider = FutureProvider.autoDispose<int>((ref) async {
  ref.watch(todayProvider);
  final userId = ref.watch(authProvider.select((a) => a.valueOrNull?.id));
  if (userId == null) return 0;
  try {
    await ref.watch(savedWordsProvider.future);
  } catch (_) {}
  return ref.watch(studyServiceProvider).fetchDueCount();
});
