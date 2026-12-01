import 'package:flutter/material.dart';
import 'package:pass_kuai/components/ui.dart';
import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/correction_diff.dart';
import 'package:pass_kuai/theme/app_colors.dart';

class CorrectionCard extends StatelessWidget {
  const CorrectionCard({
    super.key,
    required this.original,
    required this.correction,
    required this.onListen,
  });

  final String original;
  final SentenceCorrection correction;
  final VoidCallback onListen;

  @override
  Widget build(BuildContext context) {
    final syllables = correction.syllables;
    final changed = changedSyllableIndexes(original, [
      for (final s in syllables) s.hanzi,
    ]);

    return AppCard(
      color: AppColors.primarySoft,
      shadow: false,
      outlined: false,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.edit_note_rounded,
                size: 20,
                color: AppColors.primaryText,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  '이렇게 말하면 자연스러워요',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: AppWeights.label,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
              IconTileButton(
                tooltip: '고친 문장 듣기',
                icon: Icons.volume_up_rounded,
                style: IconTileStyle.outline,
                onPressed: onListen,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (syllables.isEmpty)
            Text(
              correction.sentence,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: AppWeights.hanzi,
                color: AppColors.ink,
              ),
            )
          else
            Wrap(
              spacing: 4,
              runSpacing: 6,
              children: [
                for (final (i, s) in syllables.indexed)
                  _CorrectedSyllable(syllable: s, changed: changed.contains(i)),
              ],
            ),
          const SizedBox(height: 12),
          Text(
            correction.reason,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.inkSoft,
              height: 1.5,
            ),
          ),
          if (changed.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              '밑줄 친 글자가 고친 부분이에요.',
              style: TextStyle(fontSize: 12, color: AppColors.sub),
            ),
          ],
        ],
      ),
    );
  }
}

class _CorrectedSyllable extends StatelessWidget {
  const _CorrectedSyllable({required this.syllable, required this.changed});

  final Syllable syllable;
  final bool changed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: changed ? '고친 글자 ${syllable.hanzi}' : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PinyinHanzi(
            hanzi: syllable.hanzi,
            pinyin: syllable.pinyin,
            color: toneColor(syllable.tone),
            hanziSize: 28,
          ),
          const SizedBox(height: 3),
          Container(
            width: 22,
            height: 3,
            decoration: BoxDecoration(
              color: changed ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}

class SentenceNotes extends StatelessWidget {
  const SentenceNotes({super.key, required this.notes});

  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '설명',
          style: TextStyle(fontSize: 17, fontWeight: AppWeights.title),
        ),
        const SizedBox(height: 10),
        for (final note in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.only(top: 9, left: 2),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    note,
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppColors.inkSoft,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
