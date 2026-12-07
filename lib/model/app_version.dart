class StoreRelease {
  final String minVersion;
  final String? storeUrl;

  const StoreRelease({required this.minVersion, this.storeUrl});

  factory StoreRelease.fromJson(Object? json) {
    final map = json is Map ? json : const {};
    final url = map['storeUrl'];
    return StoreRelease(
      minVersion: map['minVersion'] is String
          ? map['minVersion'] as String
          : '0.0.0',
      storeUrl: url is String && url.isNotEmpty ? url : null,
    );
  }

  bool requiresUpdate(String current) =>
      compareVersions(current, minVersion) < 0;
}

int compareVersions(String a, String b) {
  List<int> parts(String v) => [
    for (final p in v.split('+').first.split('.')) int.tryParse(p) ?? 0,
  ];
  final x = parts(a);
  final y = parts(b);
  for (var i = 0; i < 3; i++) {
    final l = i < x.length ? x[i] : 0;
    final r = i < y.length ? y[i] : 0;
    if (l != r) return l.compareTo(r);
  }
  return 0;
}
