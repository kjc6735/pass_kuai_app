import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pass_kuai/model/app_version.dart';
import 'package:pass_kuai/provider/app_update_provider.dart';
import 'package:pass_kuai/provider/app_version_repository_provider.dart';
import 'package:pass_kuai/repository/app_version_repository.dart';
import 'package:pass_kuai/screens/update/force_update_screen.dart';

class _FakeRepository extends AppVersionRepository {
  _FakeRepository(this.result) : super(dio: Dio());

  final Future<StoreRelease> Function() result;

  @override
  Future<StoreRelease> fetch({required bool ios}) => result();
}

Future<StoreRelease?> _check(
  String current,
  Future<StoreRelease> Function() result,
) {
  final container = ProviderContainer(
    overrides: [
      currentAppVersionProvider.overrideWith((ref) async => current),
      appVersionRepositoryProvider.overrideWithValue(_FakeRepository(result)),
    ],
  );
  addTearDown(container.dispose);
  return container.read(requiredUpdateProvider.future);
}

void main() {
  test('버전은 숫자 단위로 비교하고 빌드 번호는 무시한다', () {
    expect(compareVersions('1.0.1', '1.0.0'), greaterThan(0));
    expect(compareVersions('1.0.9', '1.0.10'), lessThan(0));
    expect(compareVersions('1.2', '1.2.0'), 0);
    expect(compareVersions('1.0.1+6', '1.0.1'), 0);
    expect(compareVersions('2.0.0', '1.9.9'), greaterThan(0));
  });

  test('서버 응답에서 최소 버전과 스토어 주소를 읽고, 없으면 강제하지 않는다', () {
    final release = StoreRelease.fromJson({
      'minVersion': '1.0.2',
      'storeUrl': 'https://apps.apple.com/app/id1',
    });
    expect(release.requiresUpdate('1.0.1'), isTrue);
    expect(release.requiresUpdate('1.0.2'), isFalse);
    expect(release.storeUrl, 'https://apps.apple.com/app/id1');

    final empty = StoreRelease.fromJson(null);
    expect(empty.requiresUpdate('0.0.1'), isFalse);
    expect(empty.storeUrl, isNull);
  });

  test('현재 버전이 최소 버전보다 낮을 때만 업데이트를 요구한다', () async {
    const release = StoreRelease(minVersion: '1.0.2', storeUrl: 'https://x');
    expect(await _check('1.0.1', () async => release), release);
    expect(await _check('1.0.2', () async => release), isNull);
  });

  test('버전 확인이 실패하면 앱을 막지 않는다', () async {
    expect(
      await _check(
        '1.0.0',
        () => Future.error(
          DioException(requestOptions: RequestOptions(path: '/app/version')),
        ),
      ),
      isNull,
    );
  });

  testWidgets('업데이트 화면은 스토어 주소가 있으면 버튼을, 없으면 안내만 보여 준다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ForceUpdateScreen(
          release: StoreRelease(minVersion: '1.0.2', storeUrl: 'https://x'),
        ),
      ),
    );
    expect(find.text('새 버전이 나왔어요'), findsOneWidget);
    expect(find.text('업데이트하기'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: ForceUpdateScreen(release: StoreRelease(minVersion: '1.0.2')),
      ),
    );
    expect(find.text('업데이트하기'), findsNothing);
    expect(find.textContaining('스토어에서 Pass Kuai를 찾아'), findsOneWidget);
  });
}
