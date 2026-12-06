import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
import 'package:pass_kuai/config/environment.dart';
import 'package:pass_kuai/main.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  binding.shouldPropagateDevicePointerEvents = true;

  Future<void> pause(WidgetTester tester, [int ms = 1500]) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<Finder> waitAny(
    WidgetTester tester,
    List<Finder> finders, {
    int seconds = 120,
  }) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      for (final f in finders) {
        if (f.evaluate().isNotEmpty) return f;
      }
    }
    throw TestFailure('시간 초과: $finders');
  }

  Future<void> tap(WidgetTester tester, Finder f, [int after = 1500]) async {
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(f);
    await pause(tester, after);
  }

  testWidgets('심사용 데모 흐름', (tester) async {
    await KakaoSdk.init(nativeAppKey: Environment.kakaoNativeAppKey);
    await tester.pumpWidget(const ProviderScope(child: App()));

    const step = String.fromEnvironment('DEMO_STEP');
    const loginLabel = String.fromEnvironment(
      'DEMO_LOGIN',
      defaultValue: 'Apple로 계속하기',
    );
    final login = find.text(loginLabel);
    final analyzeButton = find.text('분석하기');
    final agreeAll = find.text('모두 동의해요');

    var found = await waitAny(
      tester,
      [login, analyzeButton, agreeAll],
      seconds: 30,
    );

    if (step == 'logout') {
      if (found == analyzeButton) {
        await tap(tester, find.byTooltip('설정').first);
        await tap(tester, find.text('로그아웃'));
        await tap(tester, find.widgetWithText(TextButton, '로그아웃'));
        await waitAny(tester, [login], seconds: 30);
      }
      return;
    }

    await pause(tester, 2500);

    if (found == login) {
      await tap(tester, login, 500);
      found = await waitAny(tester, [agreeAll, analyzeButton]);
      await pause(tester, 2000);
    }

    if (found == agreeAll) {
      await tap(tester, agreeAll);
      await tap(tester, find.text('동의하고 시작하기'));
      await waitAny(tester, [analyzeButton], seconds: 30);
      await pause(tester);
    }

    await tester.tap(find.byType(TextField).first);
    await pause(tester, 800);
    await tester.enterText(find.byType(TextField).first, '我想喝一杯咖啡。');
    await pause(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await pause(tester, 800);
    await tap(tester, analyzeButton, 300);

    final sentence = find.text('我想喝一杯咖啡。');
    await waitAny(tester, [find.text('분석 결과')], seconds: 60);
    await pause(tester, 2500);
    await tap(tester, sentence.last, 2500);

    await tap(tester, find.byIcon(Icons.add).first);
    final saveSentence = find.byTooltip('문장 저장');
    if (saveSentence.evaluate().isNotEmpty) {
      await tap(tester, saveSentence.first);
    }

    await tester.pageBack();
    await pause(tester);

    await tap(tester, find.byIcon(Icons.style_outlined).last, 2500);
    final start = find.text('복습 시작');
    if (start.evaluate().isNotEmpty) {
      await tap(tester, start, 2000);
      final reveal = find.text('뜻 보기');
      if (reveal.evaluate().isNotEmpty) {
        await tap(tester, reveal, 2500);
        final known = find.text('알았어요');
        if (known.evaluate().isNotEmpty) await tap(tester, known, 2000);
      }
    }

    await tap(tester, find.byIcon(Icons.bookmarks_outlined).last, 2500);

    await tap(tester, find.byTooltip('설정').first, 2500);
    await tap(tester, find.text('계정 삭제'), 2500);
    await tap(tester, find.text('잘 쓰지 않아요'));
    await tap(tester, find.text('위 내용을 확인했고 계정을 삭제할게요'), 2000);
    await tap(tester, find.text('계정 삭제하기'), 500);
    await waitAny(tester, [login], seconds: 120);
    await pause(tester, 4000);
  });
}
