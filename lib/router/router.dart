import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pass_kuai/layout/root_shell.dart';
import 'package:pass_kuai/provider/auth_provider.dart';
import 'package:pass_kuai/screens/agreement/agreement_screen.dart';
import 'package:pass_kuai/screens/analyze/analyze_home_screen.dart';
import 'package:pass_kuai/screens/analyze/sentence_detail_screen.dart';
import 'package:pass_kuai/screens/login/login_screen.dart';
import 'package:pass_kuai/screens/settings/settings_screen.dart';
import 'package:pass_kuai/screens/splash/splash_screen.dart';
import 'package:pass_kuai/screens/study/study_screen.dart';
import 'package:pass_kuai/screens/vocab/vocab_screen.dart';

abstract final class RoutePaths {
  static const splash = '/splash';
  static const login = '/login';
  static const agreements = '/agreements';

  static const analyze = '/analyze';
  static const study = '/study';
  static const vocab = '/vocab';

  static const sentenceDetail = '/detail';
  static const settings = '/settings';
  static const deleteAccount = '/settings/delete-account';
}

abstract final class RouteNames {
  static const splash = 'splash';
  static const login = 'login';
  static const agreements = 'agreements';
  static const analyze = 'analyze';
  static const study = 'study';
  static const vocab = 'vocab';
  static const sentenceDetail = 'sentenceDetail';
  static const settings = 'settings';
  static const deleteAccount = 'deleteAccount';
}

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final _analyzeNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'analyze');
final _studyNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'study');
final _vocabNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'vocab');

String? _authRedirect(Ref ref, GoRouterState state) {
  final location = state.matchedLocation;
  if (location == RoutePaths.splash) return null;

  final user = ref.read(authProvider).valueOrNull;
  if (user == null) {
    return location == RoutePaths.login ? null : RoutePaths.login;
  }
  if (user.agreementsRequired) {
    return location == RoutePaths.agreements ? null : RoutePaths.agreements;
  }
  if (location == RoutePaths.login || location == RoutePaths.agreements) {
    return RoutePaths.analyze;
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final authChanged = ValueNotifier<int>(0);
  ref.listen(authProvider, (_, _) => authChanged.value++);

  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: RoutePaths.splash,
    debugLogDiagnostics: true,
    refreshListenable: authChanged,
    redirect: (context, state) => _authRedirect(ref, state),
    routes: [
      GoRoute(
        path: RoutePaths.splash,
        name: RouteNames.splash,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SplashScreen(),
      ),

      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const LoginScreen(),
      ),

      GoRoute(
        path: RoutePaths.agreements,
        name: RouteNames.agreements,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AgreementScreen(),
      ),

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            RootShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            navigatorKey: _analyzeNavigatorKey,
            routes: [
              GoRoute(
                path: RoutePaths.analyze,
                name: RouteNames.analyze,
                builder: (context, state) => const AnalyzeHomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _studyNavigatorKey,
            routes: [
              GoRoute(
                path: RoutePaths.study,
                name: RouteNames.study,
                builder: (context, state) => const StudyScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _vocabNavigatorKey,
            routes: [
              GoRoute(
                path: RoutePaths.vocab,
                name: RouteNames.vocab,
                builder: (context, state) => const VocabScreen(),
              ),
            ],
          ),
        ],
      ),

      GoRoute(
        path: RoutePaths.sentenceDetail,
        name: RouteNames.sentenceDetail,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            SentenceDetailScreen(sentence: state.extra),
      ),

      GoRoute(
        path: RoutePaths.settings,
        name: RouteNames.settings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),

      GoRoute(
        path: RoutePaths.deleteAccount,
        name: RouteNames.deleteAccount,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeleteAccountScreen(),
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    authChanged.dispose();
  });
  return router;
});
