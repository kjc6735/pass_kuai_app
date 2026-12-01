final _ignored = RegExp(r'[\s\p{P}\p{S}]', unicode: true);

Set<int> changedSyllableIndexes(String original, List<String> corrected) {
  final source = _chars(original);
  final target = corrected.map((h) => h.replaceAll(_ignored, '')).toList();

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

  final kept = <int>{};
  var i = 0;
  var j = 0;
  while (i < source.length && j < target.length) {
    if (source[i] == target[j]) {
      kept.add(j);
      i++;
      j++;
    } else if (lcs[i + 1][j] >= lcs[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }

  return {
    for (var k = 0; k < target.length; k++)
      if (!kept.contains(k) && target[k].isNotEmpty) k,
  };
}

List<String> _chars(String text) =>
    text.replaceAll(_ignored, '').runes.map(String.fromCharCode).toList();
