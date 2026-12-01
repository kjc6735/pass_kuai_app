import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/api/api_error.dart';
import 'package:pass_kuai/api/save_error.dart';
import 'package:pass_kuai/components/sentence_feedback.dart';
import 'package:pass_kuai/components/ui.dart';
import 'package:pass_kuai/components/word_row.dart';
import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/provider/saved_sentences_provider.dart';
import 'package:pass_kuai/provider/saved_words_provider.dart';
import 'package:pass_kuai/provider/tts_service_provider.dart';
import 'package:pass_kuai/provider/vocab_service_provider.dart';
import 'package:pass_kuai/theme/app_colors.dart';

class SentenceDetailScreen extends ConsumerWidget {
  const SentenceDetailScreen({super.key, this.sentence});

  final Object? sentence;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = sentence;
    if (data is! SentenceAnalysis) {
      return Scaffold(
        appBar: AppBar(title: const Text('문장 분석')),
        body: const MessageView(icon: Icons.help_outline, title: '문장 정보가 없어요'),
      );
    }

    final syllables = [for (final word in data.words) ...word.syllables];
    final correction = data.correction;

    return Scaffold(
      appBar: AppBar(
        title: const Text('문장 분석'),
        actions: [
          _SaveSentenceButton(sentence: data),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (correction != null) ...[
                  const Text(
                    '입력한 문장',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: AppWeights.label,
                      color: AppColors.sub,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Wrap(
                  spacing: 4,
                  runSpacing: 6,
                  children: [
                    for (final s in syllables)
                      PinyinHanzi(
                        hanzi: s.hanzi,
                        pinyin: s.pinyin,
                        color: toneColor(s.tone),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  data.translation,
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.inkSoft,
                  ),
                ),
                const SizedBox(height: 14),
                const _ToneLegend(),
              ],
            ),
          ),
          if (correction != null) ...[
            const SizedBox(height: 12),
            CorrectionCard(
              original: data.sentence,
              correction: correction,
              onListen: () =>
                  ref.read(ttsServiceProvider).speak(correction.sentence),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SoftButton(
              label: '듣기',
              icon: Icons.volume_up_rounded,
              onPressed: () =>
                  ref.read(ttsServiceProvider).speak(data.sentence),
            ),
          ),
          if (data.notes.isNotEmpty) ...[
            const SizedBox(height: 26),
            SentenceNotes(notes: data.notes),
          ],
          const SizedBox(height: 26),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text(
                '단어',
                style: TextStyle(fontSize: 17, fontWeight: AppWeights.title),
              ),
              const SizedBox(width: 6),
              Text(
                '${data.words.length}개',
                style: const TextStyle(fontSize: 13, color: AppColors.sub),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final (i, word) in data.words.indexed) ...[
            if (i > 0)
              const Divider(height: 1, thickness: 1, color: AppColors.line),
            _WordRow(sentence: data, index: i, word: word),
          ],
        ],
      ),
    );
  }
}

class _ToneLegend extends StatelessWidget {
  const _ToneLegend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final (label, tone) in const [
          ('1성', 1),
          ('2성', 2),
          ('3성', 3),
          ('4성', 4),
          ('경성', 0),
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: toneColor(tone),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: AppColors.sub),
              ),
            ],
          ),
      ],
    );
  }
}

class _WordRow extends ConsumerStatefulWidget {
  final SentenceAnalysis sentence;
  final int index;
  final WordAnalysis word;
  const _WordRow({
    required this.sentence,
    required this.index,
    required this.word,
  });

  @override
  ConsumerState<_WordRow> createState() => _WordRowState();
}

void _showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), duration: const Duration(seconds: 1)),
  );
}

void _showError(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
  );
}

class _SaveSentenceButton extends ConsumerStatefulWidget {
  const _SaveSentenceButton({required this.sentence});

  final SentenceAnalysis sentence;

  @override
  ConsumerState<_SaveSentenceButton> createState() =>
      _SaveSentenceButtonState();
}

class _SaveSentenceButtonState extends ConsumerState<_SaveSentenceButton> {
  int? _savedId;
  bool? _wanted;
  bool _syncing = false;
  bool _removeOnLeave = false;
  late final SavedSentencesNotifier _savedSentences;

  @override
  void initState() {
    super.initState();
    _savedSentences = ref.read(savedSentencesProvider.notifier);
  }

  @override
  void dispose() {
    final source = widget.sentence.source;
    if (_removeOnLeave && source is SavedSentenceSource) {
      _savedSentences.remove(source.sentenceId).catchError((Object e) {
        debugPrint('문장 삭제 실패: $e');
      });
    }
    super.dispose();
  }

  void _toggleSavedSource() {
    setState(() => _removeOnLeave = !_removeOnLeave);
    _showSnack(context, _removeOnLeave ? '단어장에서 뺐어요.' : '문장을 단어장에 저장했어요.');
  }

  int? _findSaved(List<VocabSentence>? saved) {
    if (saved == null) return null;
    final texts = {
      widget.sentence.sentence,
      ?widget.sentence.correction?.sentence,
    };
    for (final s in saved) {
      if (texts.contains(s.sentence)) return s.id;
    }
    return null;
  }

  void _toggle(bool shownSaved) {
    setState(() => _wanted = !shownSaved);
    _sync();
  }

  Future<void> _sync() async {
    if (_syncing) return;
    _syncing = true;
    final container = ProviderScope.containerOf(context, listen: false);
    final vocab = container.read(vocabServiceProvider);
    var saving = false;
    String? message;
    try {
      while (mounted) {
        final wanted = _wanted;
        final current =
            _savedId ??
            _findSaved(container.read(savedSentencesProvider).valueOrNull);
        if (wanted == null || wanted == (current != null)) break;
        saving = wanted;
        if (wanted) {
          final result = await vocab.saveSentence(widget.sentence);
          if (result == null) break;
          _savedId = result.item.id;
          message = !result.created
              ? '이미 단어장에 있어요.'
              : result.corrected
              ? '고친 문장으로 단어장에 저장했어요.'
              : '문장을 단어장에 저장했어요.';
        } else {
          await _savedSentences.remove(current!);
          _savedId = null;
          message = '단어장에서 뺐어요.';
        }
        container.invalidate(savedSentencesProvider);
      }
      if (!mounted) return;
      setState(() => _wanted = null);
      if (message != null) _showSnack(context, message);
    } catch (e, st) {
      debugPrint('문장 ${saving ? '저장' : '삭제'} 실패: $e\n$st');
      if (!mounted) return;
      setState(() => _wanted = null);
      _showError(
        context,
        saving ? friendlySaveErrorMessage(e) : friendlyErrorMessage(e),
      );
    } finally {
      _syncing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.sentence.source is SavedSentenceSource) {
      return _removeOnLeave
          ? IconTileButton(
              tooltip: '문장 저장',
              icon: Icons.bookmark_border_rounded,
              style: IconTileStyle.outline,
              onPressed: _toggleSavedSource,
            )
          : IconTileButton(
              tooltip: '단어장에서 빼기',
              icon: Icons.bookmark_rounded,
              style: IconTileStyle.filled,
              onPressed: _toggleSavedSource,
            );
    }
    final savedId =
        _savedId ?? _findSaved(ref.watch(savedSentencesProvider).valueOrNull);
    final shownSaved = _wanted ?? savedId != null;
    return shownSaved
        ? IconTileButton(
            tooltip: '단어장에서 빼기',
            icon: Icons.bookmark_rounded,
            style: IconTileStyle.filled,
            onPressed: () => _toggle(shownSaved),
          )
        : IconTileButton(
            tooltip: '문장 저장',
            icon: Icons.bookmark_border_rounded,
            style: IconTileStyle.outline,
            onPressed: () => _toggle(shownSaved),
          );
  }
}

class _WordRowState extends ConsumerState<_WordRow> {
  VocabWord? _savedWord;
  bool? _wanted;
  bool _syncing = false;

  VocabWord? _match(List<VocabWord>? saved) {
    if (saved == null) return null;
    final word = widget.word;
    for (final w in saved) {
      if (w.text == word.text &&
          w.pinyin == word.pinyin &&
          w.meaning == word.meaning) {
        return w;
      }
    }
    return null;
  }

  void _toggle(bool shownSaved) {
    setState(() => _wanted = !shownSaved);
    _sync();
  }

  Future<void> _sync() async {
    if (_syncing) return;
    _syncing = true;
    final container = ProviderScope.containerOf(context, listen: false);
    final vocab = container.read(vocabServiceProvider);
    final savedWords = container.read(savedWordsProvider.notifier);
    var saving = false;
    String? message;
    try {
      while (mounted) {
        final wanted = _wanted;
        final current =
            _savedWord ??
            _match(container.read(savedWordsProvider).valueOrNull);
        if (wanted == null || wanted == (current != null)) break;
        saving = wanted;
        if (wanted) {
          final result = await vocab.saveWord(widget.sentence, widget.index);
          _savedWord = result.item;
          message = result.created ? '단어장에 저장했어요.' : '이미 단어장에 있어요.';
        } else {
          await savedWords.remove(current!);
          _savedWord = null;
          message = '단어장에서 뺐어요.';
        }
        container.invalidate(savedWordsProvider);
      }
      if (!mounted) return;
      setState(() => _wanted = null);
      if (message != null) _showSnack(context, message);
    } catch (e, st) {
      debugPrint('단어 ${saving ? '저장' : '삭제'} 실패: $e\n$st');
      if (!mounted) return;
      setState(() => _wanted = null);
      _showError(
        context,
        saving ? friendlySaveErrorMessage(e) : friendlyErrorMessage(e),
      );
    } finally {
      _syncing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.word;
    final colors = word.syllables.length == word.text.characters.length
        ? [for (final s in word.syllables) toneColor(s.tone)]
        : null;
    final saved =
        _savedWord ?? _match(ref.watch(savedWordsProvider).valueOrNull);
    final shownSaved = _wanted ?? saved != null;

    return WordRow(
      text: word.text,
      pinyin: word.pinyin,
      meaning: word.meaning,
      pos: word.pos,
      charColors: colors,
      boxed: false,
      actions: [
        IconTileButton(
          tooltip: '${word.text} 듣기',
          icon: Icons.volume_up_rounded,
          onPressed: () => ref.read(ttsServiceProvider).speak(word.text),
        ),
        IconTileButton(
          tooltip: shownSaved
              ? '${word.text} 단어장에서 빼기'
              : '${word.text} 단어장에 저장',
          icon: shownSaved ? Icons.check_rounded : Icons.add,
          style: shownSaved ? IconTileStyle.filled : IconTileStyle.outline,
          onPressed: () => _toggle(shownSaved),
        ),
      ],
    );
  }
}
