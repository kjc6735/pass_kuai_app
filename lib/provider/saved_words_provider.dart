import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/provider/vocab_service_provider.dart';

class SavedWordsNotifier extends AsyncNotifier<List<VocabWord>> {
  @override
  Future<List<VocabWord>> build() {
    return ref.watch(vocabServiceProvider).fetchWords();
  }

  Future<void> remove(VocabWord word) async {
    final previous = state.valueOrNull ?? const [];
    state = AsyncData(previous.where((w) => w.id != word.id).toList());
    try {
      await ref.read(vocabServiceProvider).deleteWord(word);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }
}

final savedWordsProvider =
    AsyncNotifierProvider<SavedWordsNotifier, List<VocabWord>>(
      SavedWordsNotifier.new,
    );
