import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/components/ui.dart';
import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/provider/tts_service_provider.dart';
import 'package:pass_kuai/theme/app_colors.dart';

class SentenceCardView extends StatelessWidget {
  const SentenceCardView({
    super.key,
    required this.sentence,
    required this.revealed,
    required this.wordsShown,
    required this.onReveal,
    required this.onToggleWords,
    required this.onAnswer,
  });

  final VocabSentence sentence;
  final bool revealed;
  final bool wordsShown;
  final VoidCallback onReveal;
  final VoidCallback onToggleWords;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: revealed
              ? AppCard(
                  radius: 28,
                  padding: EdgeInsets.zero,
                  child: _SentenceBack(sentence: sentence),
                )
              : _SentenceFront(sentence: sentence, wordsShown: wordsShown),
        ),
        SizedBox(height: revealed ? 18 : 26),
        if (revealed)
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => onAnswer(false),
                  child: const Text('몰랐어요'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(
                  label: '알았어요',
                  onPressed: () => onAnswer(true),
                ),
              ),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onToggleWords,
                  icon: const Icon(Icons.notes_rounded, size: 20),
                  label: Text(wordsShown ? '단어 숨기기' : '단어 보기'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(label: '뜻 보기', onPressed: onReveal),
              ),
            ],
          ),
        const SizedBox(height: 10),
        Text(
          revealed ? '몰랐던 문장은 내일 다시 나와요' : '뜻을 먼저 떠올려 본 뒤 눌러 주세요',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: AppColors.sub),
        ),
      ],
    );
  }
}

class _SentenceFront extends ConsumerWidget {
  const _SentenceFront({required this.sentence, required this.wordsShown});

  final VocabSentence sentence;
  final bool wordsShown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned(
          left: 18,
          right: 18,
          top: 18,
          bottom: -10,
          child: _BackCard(color: AppColors.stackBack1),
        ),
        const Positioned(
          left: 9,
          right: 9,
          top: 9,
          bottom: -5,
          child: _BackCard(color: AppColors.stackBack2),
        ),
        Positioned.fill(
          child: AppCard(
            radius: 28,
            padding: EdgeInsets.zero,
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 28,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 56).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        '무슨 뜻일까요?',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: AppWeights.label,
                          color: AppColors.sub,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        sentence.sentence,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: AppWeights.hanzi,
                          height: 1.35,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 22),
                      IconTileButton(
                        tooltip: '문장 듣기',
                        icon: Icons.volume_up_rounded,
                        size: 56,
                        onPressed: () => ref
                            .read(ttsServiceProvider)
                            .speak(sentence.sentence),
                      ),
                      if (wordsShown && sentence.words.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        _WordList(words: sentence.words),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SentenceBack extends ConsumerWidget {
  const _SentenceBack({required this.sentence});

  final VocabSentence sentence;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sentence.sentence,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: AppWeights.hanzi,
                        height: 1.35,
                        letterSpacing: 1,
                      ),
                    ),
                    if (sentence.pinyin.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        sentence.pinyin,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: AppWeights.pinyin,
                          color: AppColors.sub,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              IconTileButton(
                tooltip: '문장 듣기',
                icon: Icons.volume_up_rounded,
                size: 48,
                onPressed: () =>
                    ref.read(ttsServiceProvider).speak(sentence.sentence),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '뜻',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: AppWeights.label,
                    color: AppColors.primaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sentence.translation,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: AppWeights.title,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          if (sentence.words.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              '단어',
              style: TextStyle(
                fontSize: 12,
                fontWeight: AppWeights.label,
                color: AppColors.sub,
              ),
            ),
            const SizedBox(height: 8),
            _WordList(words: sentence.words),
          ],
        ],
      ),
    );
  }
}

class _WordList extends StatelessWidget {
  const _WordList({required this.words});

  final List<WordAnalysis> words;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < words.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              border: i == words.length - 1
                  ? null
                  : const Border(bottom: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 64),
                  child: Text(
                    words[i].text,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: AppWeights.hanzi,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    words[i].meaning,
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _BackCard extends StatelessWidget {
  const _BackCard({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(28),
      ),
    );
  }
}
