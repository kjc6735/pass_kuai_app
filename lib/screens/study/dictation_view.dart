import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pass_kuai/components/ui.dart';
import 'package:pass_kuai/model/dictation_grade.dart';
import 'package:pass_kuai/model/vocab.dart';
import 'package:pass_kuai/provider/tts_service_provider.dart';
import 'package:pass_kuai/theme/app_colors.dart';

class DictationView extends ConsumerStatefulWidget {
  const DictationView({
    super.key,
    required this.sentence,
    required this.retry,
    required this.onGraded,
    required this.onNext,
  });

  final VocabSentence sentence;
  final bool retry;
  final ValueChanged<bool> onGraded;
  final ValueChanged<bool> onNext;

  @override
  ConsumerState<DictationView> createState() => _DictationViewState();
}

class _DictationViewState extends ConsumerState<DictationView> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _pinyinShown = false;
  DictationGrade? _grade;
  bool? _firstResult;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _practicing => _firstResult != null;

  void _submit({bool giveUp = false}) {
    final typed = giveUp ? '' : _controller.text;
    if (!giveUp && typed.trim().isEmpty) return;
    final grade = DictationGrade.of(
      widget.sentence.sentence,
      typed,
      words: widget.sentence.words,
    );
    _focus.unfocus();
    setState(() => _grade = grade);
    if (_firstResult == null) {
      _firstResult = grade.correct;
      widget.onGraded(grade.correct);
    }
  }

  void _tryAgain() {
    _controller.clear();
    setState(() => _grade = null);
    _focus.requestFocus();
  }

  void _speak(String text) => ref.read(ttsServiceProvider).speak(text);

  @override
  Widget build(BuildContext context) {
    final grade = _grade;
    if (grade == null) return _buildQuestion();
    return grade.correct ? _buildCorrect() : _buildWrong(grade);
  }

  Widget _buildQuestion() {
    final sentence = widget.sentence;
    final canSubmit = _controller.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  radius: 28,
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _practicing ? '한 번 더 써 보세요' : '이 뜻을 중국어로 써 보세요',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: AppWeights.label,
                          color: AppColors.sub,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        sentence.translation,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: AppWeights.title,
                          height: 1.4,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _HintButton(
                            icon: Icons.volume_up_rounded,
                            label: '듣기',
                            filled: true,
                            onPressed: () => _speak(sentence.sentence),
                          ),
                          if (sentence.pinyin.isNotEmpty)
                            _HintButton(
                              icon: _pinyinShown
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              label: _pinyinShown ? '병음 숨기기' : '병음 보기',
                              onPressed: () =>
                                  setState(() => _pinyinShown = !_pinyinShown),
                            ),
                        ],
                      ),
                      if (_pinyinShown) ...[
                        const SizedBox(height: 12),
                        Text(
                          sentence.pinyin,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: AppWeights.pinyin,
                            color: AppColors.primaryText,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '내 답',
                  style: TextStyle(fontSize: 14, fontWeight: AppWeights.title),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _controller,
                  focusNode: _focus,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: AppWeights.hanzi,
                  ),
                  decoration: const InputDecoration(hintText: '中文'),
                ),
                const SizedBox(height: 8),
                const Text(
                  '띄어쓰기와 문장부호는 채점하지 않아요',
                  style: TextStyle(fontSize: 12, color: AppColors.sub),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _submit(giveUp: true),
                child: const Text('모르겠어요'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PrimaryButton(
                label: '채점하기',
                onPressed: canSubmit ? _submit : null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCorrect() {
    final sentence = widget.sentence;
    final caption = _practicing && _firstResult == false
        ? '연습이라 기록은 처음 답으로 남아요'
        : widget.retry
        ? '틀린 문장 목록에서 뺐어요'
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: AppCard(
              radius: 28,
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 22),
              child: Column(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      boxShadow: primaryShadow,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 40,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _practicing && _firstResult == false
                        ? '이번엔 맞았어요!'
                        : '다 맞았어요!',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: AppWeights.title,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 20, bottom: 16),
                    child: Divider(height: 1, color: AppColors.line),
                  ),
                  Text(
                    sentence.sentence,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: AppWeights.hanzi,
                      letterSpacing: 1,
                      color: AppColors.primaryText,
                    ),
                  ),
                  if (sentence.pinyin.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      sentence.pinyin,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppWeights.pinyin,
                        color: AppColors.sub,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    sentence.translation,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: AppWeights.label,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _HintButton(
                    icon: Icons.volume_up_rounded,
                    label: '다시 듣기',
                    filled: true,
                    onPressed: () => _speak(sentence.sentence),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: '다음 문장',
          onPressed: () => widget.onNext(_firstResult ?? true),
        ),
        if (caption != null) ...[
          const SizedBox(height: 10),
          Text(
            caption,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.sub),
          ),
        ],
      ],
    );
  }

  Widget _buildWrong(DictationGrade grade) {
    final sentence = widget.sentence;
    final title = grade.gaveUp
        ? '정답을 확인해 보세요'
        : grade.onlyOrder
        ? '순서만 바꾸면 돼요'
        : grade.hasMoved
        ? '${grade.differences == 1 ? '한 글자' : '${grade.differences}글자'}가 다르고, 순서도 바뀌었어요'
        : grade.differences == 1
        ? '한 글자만 고치면 돼요'
        : '${grade.differences}글자가 달라요';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: AppCard(
              radius: 28,
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      grade.gaveUp
                          ? Container(
                              width: 64,
                              height: 64,
                              decoration: const BoxDecoration(
                                color: AppColors.primarySoft,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.lightbulb_outline_rounded,
                                size: 30,
                                color: AppColors.primaryText,
                              ),
                            )
                          : _ScoreRing(
                              written: grade.written,
                              total: grade.total,
                            ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: AppWeights.title,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              sentence.translation,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.sub,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const _Label('정답'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final c in grade.answer)
                        _AnswerChar(c, highlight: !grade.gaveUp),
                    ],
                  ),
                  if (sentence.pinyin.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      sentence.pinyin,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppWeights.pinyin,
                        color: AppColors.sub,
                      ),
                    ),
                  ],
                  if (!grade.gaveUp && grade.hasMoved) ...[
                    const SizedBox(height: 10),
                    _Legend(showWrong: grade.differences > 0),
                  ],
                  if (!grade.gaveUp) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    const _Label('내 답'),
                    const SizedBox(height: 4),
                    Text.rich(
                      TextSpan(
                        children: [
                          for (final c in grade.input)
                            TextSpan(
                              text: c.char,
                              style: c.ok ? null : _markedInput(c.mark),
                            ),
                        ],
                      ),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: AppWeights.hanzi,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                  for (final w
                      in grade.gaveUp
                          ? const <WrongWord>[]
                          : grade.wrongWords) ...[
                    const SizedBox(height: 10),
                    _WrongWordTile(
                      wrong: w,
                      onSpeak: () => _speak(w.word.text),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _tryAgain,
                child: const Text('다시 써 보기'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PrimaryButton(
                label: '다음 문장',
                onPressed: () => widget.onNext(_firstResult ?? false),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          widget.retry
              ? '이 문장은 ‘틀린 문장 다시 하기’에 남아 있어요'
              : '이 문장은 내일부터 ‘틀린 문장 다시 하기’에 나와요',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: AppColors.sub),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: AppWeights.label,
        color: AppColors.sub,
      ),
    );
  }
}

class _HintButton extends StatelessWidget {
  const _HintButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 14),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 14, fontWeight: AppWeights.title),
      ),
    );
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [Icon(icon, size: 18), const SizedBox(width: 6), Text(label)],
    );
    return filled
        ? FilledButton(
            onPressed: onPressed,
            style: style.copyWith(
              backgroundColor: const WidgetStatePropertyAll(
                AppColors.primarySoft,
              ),
              foregroundColor: const WidgetStatePropertyAll(
                AppColors.primaryText,
              ),
            ),
            child: child,
          )
        : OutlinedButton(onPressed: onPressed, style: style, child: child);
  }
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.written, required this.total});

  final int written;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$total글자 중 $written글자를 썼음',
      child: SizedBox(
        width: 64,
        height: 64,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: total == 0 ? 0 : written / total,
                strokeWidth: 8,
                strokeCap: StrokeCap.round,
                backgroundColor: AppColors.track,
                color: AppColors.primary,
              ),
            ),
            ExcludeSemantics(
              child: Text(
                '$written/$total',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: AppWeights.title,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerChar extends StatelessWidget {
  const _AnswerChar(this.char, {required this.highlight});

  final GradedChar char;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = !highlight || char.ok
        ? (AppColors.ink, null)
        : char.moved
        ? (AppColors.moved, AppColors.movedSoft)
        : (AppColors.error, AppColors.errorSoft);
    return Container(
      width: 38,
      height: 46,
      alignment: Alignment.center,
      decoration: bg == null
          ? null
          : BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: fg, width: 1.5),
            ),
      child: Text(
        char.char,
        style: TextStyle(fontSize: 26, fontWeight: AppWeights.hanzi, color: fg),
      ),
    );
  }
}

TextStyle _markedInput(CharMark mark) {
  final color = mark == CharMark.moved ? AppColors.moved : AppColors.error;
  return TextStyle(
    color: color,
    decoration: TextDecoration.underline,
    decorationColor: color,
    decorationThickness: 2,
  );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.showWrong});

  final bool showWrong;

  @override
  Widget build(BuildContext context) {
    Widget item(Color color, Color soft, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: soft,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: color, width: 1.5),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.sub)),
      ],
    );
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        item(AppColors.moved, AppColors.movedSoft, '자리가 바뀐 글자'),
        if (showWrong) item(AppColors.error, AppColors.errorSoft, '틀리거나 빠진 글자'),
      ],
    );
  }
}

class _WrongWordTile extends StatelessWidget {
  const _WrongWordTile({required this.wrong, required this.onSpeak});

  final WrongWord wrong;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final note = wrong.typedAs != null
        ? '내가 쓴 글자: ${wrong.typedAs}'
        : wrong.missing
        ? '빠뜨렸어요'
        : wrong.word.pinyin;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.errorSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Text(
            wrong.word.text,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: AppWeights.hanzi,
              color: AppColors.error,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  wrong.word.meaning,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppWeights.title,
                    color: AppColors.error,
                  ),
                ),
                if (note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    note,
                    style: const TextStyle(fontSize: 12, color: AppColors.sub),
                  ),
                ],
              ],
            ),
          ),
          IconTileButton(
            tooltip: '${wrong.word.text} 듣기',
            icon: Icons.volume_up_rounded,
            style: IconTileStyle.outline,
            onPressed: onSpeak,
          ),
        ],
      ),
    );
  }
}
