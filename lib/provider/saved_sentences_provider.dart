import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/provider/auth_provider.dart';
import 'package:pass_kuai/provider/vocab_service_provider.dart';

class SavedSentencesNotifier extends AsyncNotifier<List<VocabSentence>> {
  @override
  Future<List<VocabSentence>> build() async {
    final userId = ref.watch(authProvider.select((a) => a.valueOrNull?.id));
    if (userId == null) return const [];
    return ref.watch(vocabServiceProvider).fetchSentences();
  }

  Future<void> remove(int sentenceId) async {
    final previous = state.valueOrNull ?? const [];
    state = AsyncData(previous.where((s) => s.id != sentenceId).toList());
    try {
      await ref.read(vocabServiceProvider).deleteSentence(sentenceId);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }
}

final savedSentencesProvider =
    AsyncNotifierProvider<SavedSentencesNotifier, List<VocabSentence>>(
      SavedSentencesNotifier.new,
    );
