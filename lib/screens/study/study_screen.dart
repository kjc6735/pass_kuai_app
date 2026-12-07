import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pass_kuai/components/settings_button.dart';
import 'package:pass_kuai/components/ui.dart';
import 'package:pass_kuai/model/review.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/provider/saved_sentences_provider.dart';
import 'package:pass_kuai/provider/saved_words_provider.dart';
import 'package:pass_kuai/provider/study_service_provider.dart';
import 'package:pass_kuai/provider/tts_service_provider.dart';
import 'package:pass_kuai/router/router.dart';
import 'package:pass_kuai/screens/study/dictation_view.dart';
import 'package:pass_kuai/screens/study/sentence_card_view.dart';
import 'package:pass_kuai/service/study_service.dart';
import 'package:pass_kuai/theme/app_colors.dart';

class StudyScreen extends ConsumerStatefulWidget {
  const StudyScreen({super.key});

  @override
  ConsumerState<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends ConsumerState<StudyScreen> {
  StudySession<Object>? _session;
  ReviewMode _mode = ReviewMode.word;
  bool _revealed = false;
  bool _wordsShown = false;
  ReviewMode? _starting;

  Future<void> _start(ReviewMode mode) async {
    if (_starting != null) return;
    setState(() => _starting = mode);
    final study = ref.read(studyServiceProvider);
    try {
      final StudySession<Object> session = switch (mode) {
        ReviewMode.word => await study.start(),
        ReviewMode.sentence => await study.startSentences(),
        ReviewMode.dictation => await study.startDictation(),
        ReviewMode.retry => await study.startDictation(retry: true),
      };
      if (!mounted) return;
      setState(() {
        _session = session;
        _mode = mode;
        _revealed = false;
        _wordsShown = false;
      });
    } catch (e, st) {
      debugPrint('복습 시작 실패: $e\n$st');
      if (mounted) {
        _showMessage(
          mode == ReviewMode.word
              ? '복습할 단어를 불러오지 못했어요. 다시 시도해 주세요.'
              : '복습할 문장을 불러오지 못했어요. 다시 시도해 주세요.',
        );
      }
    } finally {
      if (mounted) setState(() => _starting = null);
    }
  }

  Future<void> _answer(bool correct) async {
    final session = _session;
    final item = session?.current;
    if (session == null || item == null) return;

    setState(() {
      session.answer(correct: correct);
      _revealed = false;
      _wordsShown = false;
    });
    final study = ref.read(studyServiceProvider);
    await _recordWithRetry(
      () => switch (item) {
        VocabSentence s => study.recordSentence(s.id, correct: correct),
        VocabWord w => study.record(w.id, correct: correct),
        _ => Future.value(),
      },
      switch (item) {
        VocabWord w => "'${w.text}' 복습 기록을 저장하지 못했어요. 이 단어는 다음에 다시 나와요.",
        _ => '문장 복습 기록을 저장하지 못했어요. 이 문장은 다음에 다시 나와요.',
      },
    );
  }

  Future<void> _recordDictation(VocabSentence sentence, bool correct) {
    final study = ref.read(studyServiceProvider);
    return _recordWithRetry(
      () => study.recordDictation(
        sentence.id,
        correct: correct,
        retry: _mode == ReviewMode.retry,
      ),
      '받아쓰기 기록을 저장하지 못했어요. 이 문장은 다음에 다시 나와요.',
    );
  }

  void _nextDictation(bool correct) {
    final session = _session;
    if (session == null) return;
    setState(() => session.answer(correct: correct));
  }

  Future<void> _recordWithRetry(
    Future<void> Function() record,
    String failMessage,
  ) async {
    try {
      await record();
    } catch (e, st) {
      debugPrint('복습 기록 1차 실패: $e\n$st');
      try {
        await record();
      } catch (e, st) {
        debugPrint('복습 기록 실패: $e\n$st');
        if (mounted) _showMessage(failMessage);
      }
    }
    if (mounted) ref.invalidate(reviewSummaryProvider);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 3)),
    );
  }

  void _close() => setState(() => _session = null);

  String get _title => switch (_mode) {
    ReviewMode.word => '복습',
    ReviewMode.sentence => '문장 카드',
    ReviewMode.dictation => '받아쓰기',
    ReviewMode.retry => '틀린 문장 다시 하기',
  };

  String _unknownLabel(int n) => switch (_mode) {
    ReviewMode.word => '내일 다시 볼 단어 $n개',
    ReviewMode.sentence => '내일 다시 볼 문장 $n개',
    ReviewMode.dictation || ReviewMode.retry => '틀린 문장 $n개',
  };

  String _doneBody(StudySession<dynamic> s) {
    final noun = _mode == ReviewMode.word ? '단어' : '문장';
    final head = switch (_mode) {
      ReviewMode.dictation || ReviewMode.retry => '문장 ${s.total}개를 받아썼어요.',
      _ => '$noun ${s.total}개를 복습했어요.',
    };
    if (s.unknown == 0) return head;
    final tail = switch (_mode) {
      ReviewMode.dictation => "틀린 문장 ${s.unknown}개는 내일부터 ‘틀린 문장 다시 하기’에 나와요.",
      ReviewMode.retry => "틀린 문장 ${s.unknown}개는 목록에 남아 있어요.",
      _ => '몰랐던 $noun ${s.unknown}개는 내일 다시 나와요.',
    };
    return '$head\n$tail';
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final inProgress = session != null && !session.isDone;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                title: inProgress ? _title : '복습',
                trailing: inProgress
                    ? TextButton(onPressed: _close, child: const Text('그만하기'))
                    : const SettingsButton(),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: switch (session) {
                  null => _ModeSelectView(starting: _starting, onStart: _start),
                  StudySession s when s.isDone => _DoneView(
                    body: _doneBody(s),
                    onClose: _close,
                  ),
                  StudySession<VocabWord> s => _CardView(
                    session: s,
                    unknownLabel: _unknownLabel(s.unknown),
                    revealed: _revealed,
                    onReveal: () => setState(() => _revealed = true),
                    onAnswer: _answer,
                  ),
                  StudySession<VocabSentence> s => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ProgressRow(
                        session: s,
                        unknownLabel: _unknownLabel(s.unknown),
                      ),
                      const SizedBox(height: 20),
                      Expanded(
                        child: _mode == ReviewMode.sentence
                            ? SentenceCardView(
                                sentence: s.current!,
                                revealed: _revealed,
                                wordsShown: _wordsShown,
                                onReveal: () =>
                                    setState(() => _revealed = true),
                                onToggleWords: () =>
                                    setState(() => _wordsShown = !_wordsShown),
                                onAnswer: _answer,
                              )
                            : DictationView(
                                key: ValueKey(s.finished),
                                sentence: s.current!,
                                retry: _mode == ReviewMode.retry,
                                onGraded: (correct) =>
                                    _recordDictation(s.current!, correct),
                                onNext: _nextDictation,
                              ),
                      ),
                    ],
                  ),
                  StudySession() => const SizedBox.shrink(),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeSelectView extends ConsumerWidget {
  const _ModeSelectView({required this.starting, required this.onStart});

  final ReviewMode? starting;
  final ValueChanged<ReviewMode> onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary =
        ref.watch(reviewSummaryProvider).valueOrNull ?? const ReviewSummary();
    final hasWords =
        (ref.watch(savedWordsProvider).valueOrNull ?? const []).isNotEmpty;
    final hasSentences =
        (ref.watch(savedSentencesProvider).valueOrNull ?? const []).isNotEmpty;

    if (!hasWords && !hasSentences && summary.cardDue == 0) {
      return MessageView(
        icon: Icons.bookmark_add_outlined,
        title: '아직 저장한 단어나 문장이 없어요',
        body: '문장을 분석하고 저장하면\n여기서 복습할 수 있어요.',
        action: PrimaryButton(
          label: '문장 분석하러 가기',
          onPressed: () => context.go(RoutePaths.analyze),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const Text(
          '오늘은 어떻게 복습할까요?',
          style: TextStyle(fontSize: 15, color: AppColors.sub),
        ),
        const SizedBox(height: 20),
        _ModeTile(
          icon: Icons.style_outlined,
          title: '단어 카드',
          description: '단어 뜻을 떠올리고 알았는지 골라요',
          due: summary.word.due,
          emptyText: hasWords ? '오늘 복습할 단어가 없어요' : '단어를 저장하면 복습할 수 있어요',
          loading: starting == ReviewMode.word,
          onTap: () => onStart(ReviewMode.word),
        ),
        const SizedBox(height: 12),
        _ModeTile(
          icon: Icons.subject_rounded,
          title: '문장 카드',
          description: '문장 뜻을 떠올리고 알았는지 골라요',
          due: summary.sentence.due,
          emptyText: hasSentences ? '오늘 복습할 문장이 없어요' : '문장을 저장하면 복습할 수 있어요',
          loading: starting == ReviewMode.sentence,
          onTap: () => onStart(ReviewMode.sentence),
        ),
        const SizedBox(height: 12),
        _ModeTile(
          icon: Icons.edit_outlined,
          title: '받아쓰기',
          description: '한국어 뜻을 보고 중국어로 써요',
          due: summary.dictation.due,
          emptyText: hasSentences ? '오늘 받아쓸 문장을 다 풀었어요' : '문장을 저장하면 연습할 수 있어요',
          loading: starting == ReviewMode.dictation,
          onTap: () => onStart(ReviewMode.dictation),
        ),
        const SizedBox(height: 12),
        _ModeTile(
          icon: Icons.replay_rounded,
          title: '틀린 문장 다시 하기',
          description: '받아쓰기에서 틀린 문장을 다시 써요',
          due: summary.retry.due,
          emptyText: summary.retry.total > 0
              ? '오늘 다시 할 문장을 다 풀었어요'
              : '받아쓰기에서 틀린 문장이 여기 모여요',
          loading: starting == ReviewMode.retry,
          onTap: () => onStart(ReviewMode.retry),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 20,
                color: AppColors.primaryText,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  '문장 카드와 받아쓰기는 단어장에 저장한 문장으로 연습해요. 받아쓰기에는 중국어 키보드(병음 입력)가 필요해요.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: AppColors.primaryText,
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

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.due,
    required this.emptyText,
    required this.loading,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final int due;
  final String emptyText;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = due > 0;
    return AppCard(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      onTap: enabled && !loading ? onTap : null,
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, size: 26, color: AppColors.primaryText),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: AppWeights.title,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  enabled ? description : emptyText,
                  style: const TextStyle(fontSize: 14, color: AppColors.sub),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (loading)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$due',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: AppWeights.title,
                    color: enabled ? AppColors.primaryText : AppColors.sub,
                  ),
                ),
                const Text(
                  '오늘 복습',
                  style: TextStyle(fontSize: 12, color: AppColors.sub),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({required this.session, required this.unknownLabel});

  final StudySession<Object> session;
  final String unknownLabel;

  @override
  Widget build(BuildContext context) {
    final progress = session.total == 0
        ? 0.0
        : session.finished / session.total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(value: progress, minHeight: 10),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${session.finished} / ${session.total}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: AppWeights.label,
                color: AppColors.primaryText,
              ),
            ),
          ],
        ),
        if (session.unknown > 0) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.replay_rounded, size: 16, color: AppColors.sub),
              const SizedBox(width: 4),
              Text(
                unknownLabel,
                style: const TextStyle(fontSize: 13, color: AppColors.sub),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _CardView extends StatelessWidget {
  const _CardView({
    required this.session,
    required this.unknownLabel,
    required this.revealed,
    required this.onReveal,
    required this.onAnswer,
  });

  final StudySession<VocabWord> session;
  final String unknownLabel;
  final bool revealed;
  final VoidCallback onReveal;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final word = session.current!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProgressRow(session: session, unknownLabel: unknownLabel),
        const SizedBox(height: 20),
        Expanded(
          child: Stack(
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
                  onTap: revealed ? null : onReveal,
                  padding: const EdgeInsets.all(24),
                  child: _CardFace(word: word, revealed: revealed),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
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
          PrimaryButton(label: '뜻 보기', onPressed: onReveal),
        const SizedBox(height: 10),
        const Text(
          '몰랐던 단어는 이번엔 넘어가고 내일 다시 나와요',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.sub),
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

class _CardFace extends ConsumerWidget {
  const _CardFace({required this.word, required this.revealed});

  final VocabWord word;
  final bool revealed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syllables = word.syllables;
    final chars = word.text.characters.toList();
    final colored = revealed && syllables.length == chars.length;
    const hanziStyle = TextStyle(
      fontSize: 76,
      fontWeight: AppWeights.hanziLarge,
      color: AppColors.ink,
      height: 1.1,
    );

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: colored
              ? Text.rich(
                  TextSpan(
                    children: [
                      for (var i = 0; i < chars.length; i++)
                        TextSpan(
                          text: chars[i],
                          style: hanziStyle.copyWith(
                            color: toneColor(syllables[i].tone),
                          ),
                        ),
                    ],
                  ),
                )
              : Text(word.text, style: hanziStyle),
        ),
        const SizedBox(height: 14),
        if (revealed) ...[
          Text(
            word.pinyin,
            style: TextStyle(
              fontSize: 26,
              fontWeight: AppWeights.pinyin,
              color: syllables.length == 1
                  ? toneColor(syllables.first.tone)
                  : AppColors.ink,
            ),
          ),
          Container(
            width: 48,
            height: 2,
            margin: const EdgeInsets.symmetric(vertical: 18),
            color: AppColors.track,
          ),
          Text(
            word.meaning,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: AppWeights.label),
          ),
          if (word.pos != null && word.pos!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              word.pos!,
              style: const TextStyle(fontSize: 14, color: AppColors.sub),
            ),
          ],
          const SizedBox(height: 22),
          IconTileButton(
            tooltip: '${word.text} 듣기',
            icon: Icons.volume_up_rounded,
            size: 56,
            onPressed: () => ref.read(ttsServiceProvider).speak(word.text),
          ),
        ] else
          const Text(
            '눌러서 뜻 보기',
            style: TextStyle(color: AppColors.sub, fontWeight: FontWeight.w600),
          ),
      ],
    );
  }
}

class _DoneView extends StatelessWidget {
  const _DoneView({required this.body, required this.onClose});

  final String body;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return MessageView(
      icon: Icons.celebration_outlined,
      title: '오늘 복습 끝!',
      body: body,
      action: PrimaryButton(label: '확인', onPressed: onClose),
    );
  }
}
