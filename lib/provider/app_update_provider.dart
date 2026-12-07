import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pass_kuai/model/app_version.dart';
import 'package:pass_kuai/provider/app_version_repository_provider.dart';

final currentAppVersionProvider = FutureProvider<String>(
  (ref) async => (await PackageInfo.fromPlatform()).version,
);

final requiredUpdateProvider = FutureProvider<StoreRelease?>((ref) async {
  if (kIsWeb) return null;
  final ios = defaultTargetPlatform == TargetPlatform.iOS;
  if (!ios && defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    final current = await ref.watch(currentAppVersionProvider.future);
    final release = await ref
        .watch(appVersionRepositoryProvider)
        .fetch(ios: ios);
    return release.requiresUpdate(current) ? release : null;
  } catch (_) {
    return null;
  }
});
