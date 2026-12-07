import 'package:pass_kuai/model/analyze_result.dart';
import 'package:pass_kuai/model/correction_diff.dart';

class GradedChar {
  final String char;
  final bool ok;

  const GradedChar(this.char, {required this.ok});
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
    final pairs = alignChars(a, b);

    final answerOk = List.filled(a.length, false);
    final inputOk = List.filled(b.length, false);
    final runs = <({List<int> removed, List<int> added})>[];
    var open = false;
    for (final p in pairs) {
      if (p.source != null && p.target != null) {
        answerOk[p.source!] = true;
        inputOk[p.target!] = true;
        open = false;
        continue;
      }
      if (!open) runs.add((removed: <int>[], added: <int>[]));
      open = true;
      if (p.source != null) runs.last.removed.add(p.source!);
      if (p.target != null) runs.last.added.add(p.target!);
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
      bool inWord(int k) => k >= start && k < end;
      if (answerOk.sublist(start, end).every((ok) => ok)) continue;
      final touching = runs.where((r) => r.removed.any(inWord)).toList();
      final single =
          touching.length == 1 && touching.first.removed.every(inWord)
          ? touching.first
          : null;
      wrongWords.add(
        WrongWord(
          word,
          typedAs: single != null && single.added.isNotEmpty
              ? single.added.map((k) => b[k]).join()
              : null,
          missing: single != null && single.added.isEmpty,
        ),
      );
    }

    return DictationGrade(
      answer: [
        for (var k = 0; k < a.length; k++) GradedChar(a[k], ok: answerOk[k]),
      ],
      input: [
        for (var k = 0; k < b.length; k++) GradedChar(b[k], ok: inputOk[k]),
      ],
      wrongWords: wrongWords,
    );
  }

  bool get gaveUp => input.isEmpty;
  int get total => answer.length;
  int get matched => answer.where((c) => c.ok).length;
  bool get correct =>
      answer.isNotEmpty && matched == total && input.every((c) => c.ok);
  int get differences {
    final missing = total - matched;
    final extra = input.where((c) => !c.ok).length;
    return missing > extra ? missing : extra;
  }
}
