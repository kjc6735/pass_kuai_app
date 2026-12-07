import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
import 'package:pass_kuai/config/environment.dart';
import 'package:pass_kuai/provider/app_update_provider.dart';
import 'package:pass_kuai/router/router.dart';
import 'package:pass_kuai/screens/update/force_update_screen.dart';
import 'package:pass_kuai/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Environment.kakaoNativeAppKey.isNotEmpty) {
    await KakaoSdk.init(nativeAppKey: Environment.kakaoNativeAppKey);
  }
  runApp(const ProviderScope(child: App()));
}

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(requiredUpdateProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = ref.watch(requiredUpdateProvider).valueOrNull;
    return MaterialApp.router(
      title: 'pass_kuai',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => update == null
          ? child ?? const SizedBox.shrink()
          : ForceUpdateScreen(release: update),
    );
  }
}
