final _ignored = RegExp(r'[\s\p{P}\p{S}]', unicode: true);

String stripIgnored(String text) => text.replaceAll(_ignored, '');

List<String> comparableChars(String text) =>
    stripIgnored(text).runes.map(String.fromCharCode).toList();

typedef AlignedPair = ({int? source, int? target});

List<AlignedPair> alignChars(List<String> source, List<String> target) {
  final rows = source.length + 1;
  final cols = target.length + 1;
  final lcs = List.generate(rows, (_) => List.filled(cols, 0));
  for (var i = source.length - 1; i >= 0; i--) {
    for (var j = target.length - 1; j >= 0; j--) {
      lcs[i][j] = source[i] == target[j]
          ? lcs[i + 1][j + 1] + 1
          : (lcs[i + 1][j] > lcs[i][j + 1] ? lcs[i + 1][j] : lcs[i][j + 1]);
    }
  }

  final pairs = <AlignedPair>[];
  var i = 0;
  var j = 0;
  while (i < source.length && j < target.length) {
    if (source[i] == target[j]) {
      pairs.add((source: i++, target: j++));
    } else if (lcs[i + 1][j] >= lcs[i][j + 1]) {
      pairs.add((source: i++, target: null));
    } else {
      pairs.add((source: null, target: j++));
    }
  }
  while (i < source.length) {
    pairs.add((source: i++, target: null));
  }
  while (j < target.length) {
    pairs.add((source: null, target: j++));
  }
  return pairs;
}

Set<int> changedSyllableIndexes(String original, List<String> corrected) {
  final target = corrected.map(stripIgnored).toList();
  final kept = {
    for (final p in alignChars(comparableChars(original), target))
      if (p.source != null && p.target != null) p.target!,
  };
  return {
    for (var k = 0; k < target.length; k++)
      if (!kept.contains(k) && target[k].isNotEmpty) k,
  };
}
