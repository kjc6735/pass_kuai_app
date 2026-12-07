import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/correction_diff.dart';

enum CharMark { ok, moved, wrong }

class GradedChar {
  final String char;
  final CharMark mark;

  const GradedChar(this.char, this.mark);

  bool get ok => mark == CharMark.ok;
  bool get moved => mark == CharMark.moved;
  bool get wrong => mark == CharMark.wrong;
}

class WrongWord {
  final WordAnalysis word;
  final String? typedAs;
  final bool missing;

  const WrongWord(this.word, {this.typedAs, this.missing = false});
}

class DictationGrade {
  final List<GradedChar> answer;
  final List<GradedChar> input;
  final List<WrongWord> wrongWords;

  const DictationGrade({
    required this.answer,
    required this.input,
    required this.wrongWords,
  });

  static const maxWrongWords = 3;

  factory DictationGrade.of(
    String sentence,
    String typed, {
    List<WordAnalysis> words = const [],
  }) {
    final a = comparableChars(sentence);
    final b = comparableChars(typed);

    final answerMarks = List.filled(a.length, CharMark.wrong);
    final inputMarks = List.filled(b.length, CharMark.wrong);
    final runs = <({List<int> removed, List<int> added})>[];
    var open = false;
    for (final p in alignChars(a, b)) {
      if (p.source != null && p.target != null) {
        answerMarks[p.source!] = CharMark.ok;
        inputMarks[p.target!] = CharMark.ok;
        open = false;
        continue;
      }
      if (!open) runs.add((removed: <int>[], added: <int>[]));
      open = true;
      if (p.source != null) runs.last.removed.add(p.source!);
      if (p.target != null) runs.last.added.add(p.target!);
    }

    final spare = <String, int>{};
    for (var k = 0; k < b.length; k++) {
      if (inputMarks[k] == CharMark.wrong) spare[b[k]] = (spare[b[k]] ?? 0) + 1;
    }
    final movedCount = <String, int>{};
    for (var k = 0; k < a.length; k++) {
      final left = spare[a[k]] ?? 0;
      if (answerMarks[k] != CharMark.wrong || left == 0) continue;
      answerMarks[k] = CharMark.moved;
      spare[a[k]] = left - 1;
      movedCount[a[k]] = (movedCount[a[k]] ?? 0) + 1;
    }
    for (var k = 0; k < b.length; k++) {
      final left = movedCount[b[k]] ?? 0;
      if (inputMarks[k] != CharMark.wrong || left == 0) continue;
      inputMarks[k] = CharMark.moved;
      movedCount[b[k]] = left - 1;
    }

    final wrongWords = <WrongWord>[];
    var cursor = 0;
    final joined = a.join();
    for (final word in words) {
      if (wrongWords.length >= maxWrongWords) break;
      final text = stripIgnored(word.text);
      if (text.isEmpty) continue;
      final at = joined.indexOf(text, cursor);
      if (at < 0) continue;
      final start = joined.substring(0, at).runes.length;
      final end = start + text.runes.length;
      cursor = at + text.length;
      bool wrongInWord(int k) =>
          k >= start && k < end && answerMarks[k] == CharMark.wrong;
      if (!List.generate(end - start, (k) => start + k).any(wrongInWord)) {
        continue;
      }
      final touching = runs.where((r) => r.removed.any(wrongInWord)).toList();
      final single = touching.length == 1 ? touching.first : null;
      final removed = single?.removed
          .where((k) => answerMarks[k] == CharMark.wrong)
          .toList();
      final added = single?.added
          .where((k) => inputMarks[k] == CharMark.wrong)
          .toList();
      final onlyThisWord = removed != null && removed.every(wrongInWord);
      wrongWords.add(
        WrongWord(
          word,
          typedAs: onlyThisWord && added!.isNotEmpty
              ? added.map((k) => b[k]).join()
              : null,
          missing: onlyThisWord && added!.isEmpty,
        ),
      );
    }

    return DictationGrade(
      answer: [
        for (var k = 0; k < a.length; k++) GradedChar(a[k], answerMarks[k]),
      ],
      input: [
        for (var k = 0; k < b.length; k++) GradedChar(b[k], inputMarks[k]),
      ],
      wrongWords: wrongWords,
    );
  }

  bool get gaveUp => input.isEmpty;
  int get total => answer.length;
  int get written => answer.where((c) => !c.wrong).length;
  bool get correct =>
      answer.isNotEmpty &&
      answer.every((c) => c.ok) &&
      input.every((c) => c.ok);
  bool get hasMoved => answer.any((c) => c.moved);
  bool get onlyOrder =>
      !correct &&
      hasMoved &&
      !answer.any((c) => c.wrong) &&
      !input.any((c) => c.wrong);
  int get differences {
    final missing = answer.where((c) => c.wrong).length;
    final extra = input.where((c) => c.wrong).length;
    return missing > extra ? missing : extra;
  }
}
