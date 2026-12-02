# 라우팅 (go_router)

이 문서는 pass_kuai 앱이 **go_router**로 화면을 어떻게 연결하는지 설명합니다. go_router를 처음 보는 사람도 이 프로젝트 코드를 읽고 이해할 수 있도록 썼습니다.

> 2026-12-02 다시 씀. 라우터가 전역 변수에서 `routerProvider`로 바뀌었고, 로그인 상태에 따라 화면을 보내는 `redirect`와 로그인·약관·설정·계정 삭제 화면을 반영했습니다. 단어장 → 문장 상세는 `VocabSentence.toAnalysis()`를 씁니다.
> 참조는 줄번호 대신 `파일경로` + 이름으로 적습니다.

- 패키지: `go_router: ^17.3.0`
- 관련 파일
  - `lib/router/router.dart`: 경로 상수, `redirect`, 라우터 정의(`routerProvider`)
  - `lib/layout/root_shell.dart`: 하단 탭바가 있는 껍데기(Shell) 화면
  - `lib/main.dart`: `MaterialApp.router`에 라우터 연결

관련 문서: [api.md](./api.md) · [repository.md](./repository.md) · [model.md](./model.md) · [provider.md](./provider.md)

---

## 1. 큰 그림

```
main.dart
  └─ ProviderScope
       └─ App → MaterialApp.router(routerConfig: ref.watch(routerProvider))
                    │
                    ▼
               GoRouter (root navigator: _rootNavigatorKey, redirect: _authRedirect)
                 ├─ /splash          SplashScreen
                 ├─ /login           LoginScreen
                 ├─ /agreements      AgreementScreen
                 ├─ StatefulShellRoute.indexedStack → RootShell(하단 탭바)
                 │    ├─ Branch 0 (_analyzeNavigatorKey)  /analyze  AnalyzeHomeScreen
                 │    ├─ Branch 1 (_studyNavigatorKey)    /study    StudyScreen
                 │    └─ Branch 2 (_vocabNavigatorKey)    /vocab    VocabScreen
                 ├─ /detail                    SentenceDetailScreen  (탭바 위 전체화면)
                 ├─ /settings                  SettingsScreen        (탭바 위 전체화면)
                 └─ /settings/delete-account   DeleteAccountScreen   (탭바 위 전체화면)
```

`MaterialApp.router`를 쓰면 화면 이동을 `Navigator.push(MaterialPageRoute(...))` 대신 go_router가 **경로 문자열**로 관리합니다.

---

## 2. 로그인 상태에 따른 이동 (`redirect`)

```dart
// lib/router/router.dart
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
```

`redirect`는 **모든 이동 직전에** 불립니다. `null`을 돌려주면 원래 가려던 곳으로, 경로를 돌려주면 그곳으로 대신 갑니다.

| 상태 | 결과 |
|---|---|
| 스플래시 | 그대로 둠(세션 복원 중) |
| 로그아웃 | 어디로 가든 `/login` |
| 로그인했지만 약관 동의 필요 | 어디로 가든 `/agreements` |
| 로그인 + 동의 완료 | `/login`·`/agreements`로 가려 하면 `/analyze`, 나머지는 그대로 |

**로그인 상태가 바뀌면 자동으로 다시 계산합니다.**

```dart
final routerProvider = Provider<GoRouter>((ref) {
  final authChanged = ValueNotifier<int>(0);
  ref.listen(authProvider, (_, _) => authChanged.value++);

  final router = GoRouter(
    ...
    refreshListenable: authChanged,
    redirect: (context, state) => _authRedirect(ref, state),
    ...
  );
  ref.onDispose(() { router.dispose(); authChanged.dispose(); });
  return router;
});
```

- `refreshListenable`이 바뀔 때마다 go_router는 현재 위치로 `redirect`를 다시 돌립니다.
- 그래서 화면에는 "로그인 성공하면 분석 화면으로 가라" 같은 코드가 없습니다. `authProvider`의 state만 바꾸면 라우터가 알아서 보냅니다.
  - 로그인 성공 → `/login`에 있으므로 `/analyze`(또는 `/agreements`)로
  - 약관 동의 후 `reloadUser()` → `agreementsRequired: false` → `/analyze`로
  - 로그아웃·계정 삭제·세션 만료 → `/login`으로
- 라우터 안에서 `ref`를 쓰려고 라우터를 Riverpod provider로 만들었습니다.

### 앱 시작 흐름

1. `initialLocation: RoutePaths.splash`라서 `/splash`로 시작
2. `SplashScreen._bootstrap`이 세션 복원(`authProvider.future`)과 최소 1.6초를 함께 기다림
3. `context.go(RoutePaths.analyze)` → `redirect`가 상태에 맞게 `/login`·`/agreements`·`/analyze` 중 하나로 보냄

---

## 3. 기초 개념 (이 프로젝트 코드로)

### 3.1 GoRoute: "경로 하나 = 화면 하나"

```dart
GoRoute(
  path: RoutePaths.splash,      // '/splash'
  name: RouteNames.splash,      // 'splash'
  parentNavigatorKey: _rootNavigatorKey,
  builder: (context, state) => const SplashScreen(),
),
```

- `path`: 화면의 주소. `context.go('/splash')`처럼 씁니다.
- `name`: 주소 대신 쓰는 별명. `context.pushNamed('splash')`처럼 씁니다.
- `builder`: 그릴 위젯. `state`(`GoRouterState`)에 현재 경로와 `extra`(넘겨받은 데이터)가 들어 있습니다.

### 3.2 Navigator와 navigatorKey

`Navigator`는 "화면 스택"(뒤로 가기를 하면 하나씩 빠지는 목록)을 관리합니다. 이 프로젝트에는 Navigator가 **4개** 있습니다.

| 키 | 역할 |
|---|---|
| `_rootNavigatorKey` | 앱 전체를 덮는 최상위 스택. 스플래시·로그인·약관, 탭 껍데기(RootShell), 문장 상세·설정이 여기에 쌓임 |
| `_analyzeNavigatorKey` | 분석 탭 안쪽 스택 |
| `_studyNavigatorKey` | 복습 탭 안쪽 스택 |
| `_vocabNavigatorKey` | 단어장 탭 안쪽 스택 |

탭마다 Navigator가 따로 있어서, 탭 A에서 몇 단계 들어간 뒤 탭 B에 갔다 와도 탭 A의 스택이 그대로 남습니다.

### 3.3 StatefulShellRoute.indexedStack: 하단 탭

- **Shell(껍데기)**: 여러 화면이 공유하는 바깥 틀. 여기서는 하단 탭바가 있는 `RootShell`
- **StatefulShellBranch**: 탭 하나. `branches` 리스트의 **순서가 곧 탭 인덱스**(0=분석, 1=복습, 2=단어장)
- **Stateful**: 탭을 바꿔도 각 탭의 상태(스크롤, 입력값, 내부 스택)가 유지됨
- **`.indexedStack`**: 모든 탭을 메모리에 올려 두고 현재 탭만 보여 줌. 탭을 오가도 위젯을 다시 만들지 않음
- `builder`가 받는 `navigationShell`은 "현재 탭의 화면 + 탭 전환 기능"입니다. `RootShell`이 `Scaffold(body: navigationShell)`에 넣고 아래에 탭바를 붙입니다.

### 3.4 parentNavigatorKey: "이 화면을 어느 스택에 올릴까"

`/detail`, `/settings` 등은 `parentNavigatorKey: _rootNavigatorKey`라서 **최상위 스택**에 올라갑니다. 최상위 스택은 `RootShell` 위에 있으므로 **탭바까지 가리는 전체화면**이 됩니다.

이 화면들은 Shell 바깥의 최상위 `routes`에 있어서 키를 생략해도 root에 쌓입니다. 의도를 드러내려고 적어 둔 것입니다. 키가 꼭 필요한 경우는 탭 Branch 안에 중첩된 라우트를 전체화면으로 띄울 때입니다.

---

## 4. 화면 지도

### 4.1 경로 / 이름 / 화면 표

| 경로 (`RoutePaths`) | 이름 (`RouteNames`) | 화면 | 파일 | 쌓이는 곳 | `extra` |
|---|---|---|---|---|---|
| `/splash` | `splash` | `SplashScreen` | `lib/screens/splash/splash_screen.dart` | root | 없음 |
| `/login` | `login` | `LoginScreen` | `lib/screens/login/login_screen.dart` | root | 없음 |
| `/agreements` | `agreements` | `AgreementScreen` | `lib/screens/agreement/agreement_screen.dart` | root | 없음 |
| `/analyze` | `analyze` | `AnalyzeHomeScreen` | `lib/screens/analyze/analyze_home_screen.dart` | 탭 0 (분석) | 없음 |
| `/study` | `study` | `StudyScreen` | `lib/screens/study/study_screen.dart` | 탭 1 (복습) | 없음 |
| `/vocab` | `vocab` | `VocabScreen` | `lib/screens/vocab/vocab_screen.dart` | 탭 2 (단어장) | 없음 |
| `/detail` | `sentenceDetail` | `SentenceDetailScreen` | `lib/screens/analyze/sentence_detail_screen.dart` | root (전체화면) | `SentenceAnalysis` |
| `/settings` | `settings` | `SettingsScreen` | `lib/screens/settings/settings_screen.dart` | root (전체화면) | 없음 |
| `/settings/delete-account` | `deleteAccount` | `DeleteAccountScreen` | 같은 파일 | root (전체화면) | 없음 |

탭 라벨은 `RootShell._tabs`에 있습니다: `분석` / `복습` / `단어장`. 경로 이름은 `study`지만 화면 라벨은 **"복습"**입니다.

### 4.2 이동 흐름

```mermaid
flowchart TD
  subgraph ROOT["root Navigator"]
    SPLASH["/splash"]
    LOGIN["/login"]
    AGREE["/agreements"]
    subgraph SHELL["RootShell (하단 탭바)"]
      A["탭0 /analyze"]
      S["탭1 /study (복습)"]
      V["탭2 /vocab"]
    end
    DETAIL["/detail<br/>문장 상세"]
    SETTINGS["/settings"]
    DELETE["/settings/delete-account"]
  end

  SPLASH -- "go /analyze → redirect" --> LOGIN & AGREE & A
  LOGIN -- "로그인 → redirect" --> AGREE & A
  AGREE -- "동의 → redirect" --> A
  A -- "go /study (복습 카드)" --> S
  S -- "go /analyze (빈 상태 버튼)" --> A
  A -- "pushNamed sentenceDetail" --> DETAIL
  V -- "pushNamed sentenceDetail" --> DETAIL
  SHELL -- "pushNamed settings (헤더 프로필 버튼)" --> SETTINGS
  SETTINGS -- "pushNamed deleteAccount" --> DELETE
  SETTINGS & DELETE -- "로그아웃·삭제 → redirect" --> LOGIN
```

---

## 5. RoutePaths / RouteNames 상수

경로 문자열을 화면마다 직접 쓰면 오타를 컴파일러가 못 잡습니다. `RoutePaths`·`RouteNames`(`abstract final class`, 상수 묶음 전용)에 모아 두고 씁니다.

- **경로**와 **이름**은 별개입니다. `RoutePaths.sentenceDetail`은 `'/detail'`, `RouteNames.sentenceDetail`은 `'sentenceDetail'`.
- 사용 패턴
  - `go`는 경로 상수와: `context.go(RoutePaths.analyze)`
  - `push`는 이름 상수와: `context.pushNamed(RouteNames.sentenceDetail, extra: ...)`

---

## 6. go vs push

| | `context.go(...)` | `context.pushNamed(...)` |
|---|---|---|
| 의미 | 이 주소로 **이동**. 스택을 그 주소에 맞게 다시 구성 | 현재 화면 **위에 쌓기** |
| 뒤로 가기 | 이전 화면으로 돌아가지 않음 | 원래 화면으로 돌아옴 |
| 이 프로젝트 용도 | 스플래시 → 탭, 탭 → 다른 탭 | 탭 → 문장 상세·설정, 설정 → 계정 삭제 |

탭 경로로 `go`하면 그 경로가 속한 Branch로 **탭이 바뀝니다**. `context.go(RoutePaths.study)`는 "복습 탭으로 가라"와 같습니다.

### 6.1 실제 사용 위치

| 위치 | 호출 | 설명 |
|---|---|---|
| `SplashScreen._bootstrap` | `context.go(RoutePaths.analyze)` | 세션 복원 후. 실제 도착지는 `redirect`가 정함 |
| `AnalyzeHomeScreen` `_DueCard` | `context.go(RoutePaths.study)` | 복습 안내 카드 → 복습 탭 |
| `StudyScreen` `_StartView` | `context.go(RoutePaths.analyze)` | 저장한 단어가 없을 때 "문장 분석하러 가기" |
| `AnalyzeHomeScreen` 결과 목록 | `context.pushNamed(RouteNames.sentenceDetail, extra: sentence)` | 분석 결과 문장 → 문장 상세 |
| `VocabScreen` `_SavedSentenceList` | `context.pushNamed(RouteNames.sentenceDetail, extra: s.toAnalysis())` | 단어장 문장 → 같은 문장 상세 화면 |
| `SettingsButton` (`lib/components/settings_button.dart`) | `context.pushNamed(RouteNames.settings)` | 각 탭 헤더 오른쪽 위 프로필 버튼 |
| `SettingsScreen` | `context.pushNamed(RouteNames.deleteAccount)` | 계정 삭제 화면 |
| `RootShell._onTap` | `navigationShell.goBranch(...)` | 하단 탭 클릭 (7장) |

로그인·약관 동의·로그아웃·계정 삭제 뒤에는 `go`를 부르지 않습니다. `authProvider`가 바뀌면 `redirect`가 보냅니다(2장).

### 6.2 뒤로 가기

push로 쌓인 화면은 Flutter `AppBar`가 뒤로 가기 버튼을 자동으로 붙이고, Android 뒤로 가기·iOS 스와이프도 go_router가 처리합니다. 코드에서 `Navigator.pop`을 직접 부르는 곳은 확인 다이얼로그(`showDialog`)를 닫을 때뿐입니다.

---

## 7. RootShell의 탭 전환

```dart
// lib/layout/root_shell.dart
void _onTap(int index) {
  HapticFeedback.selectionClick();
  navigationShell.goBranch(
    index,
    initialLocation: index == navigationShell.currentIndex,
  );
}
```

- `goBranch(index)`: 그 탭의 **마지막 상태(스택)를 복원**하며 전환
- `initialLocation: true`: 그 탭의 첫 화면으로 리셋. **이미 선택된 탭을 다시 누를 때만** `true`라서, 흔한 "탭 다시 누르면 처음으로" 동작이 됩니다.
- 탭바(`_FloatingTabBar`, `_TabItem`)는 go_router와 무관한 커스텀 위젯입니다. 복습 탭 배지는 `ref.watch(dueCountProvider)`에서 옵니다([provider.md](./provider.md)).
- `RootShell`은 `AppLifecycleListener`로 앱 복귀 때 `todayProvider.refresh()`를 부르려고 `ConsumerStatefulWidget`입니다.
- **탭 순서 주의**: `_tabs` 순서와 `branches` 순서가 같아야 합니다. 둘을 잇는 것은 인덱스뿐입니다.

---

## 8. state.extra로 데이터 넘기기

```dart
// 넘기는 쪽
context.pushNamed(RouteNames.sentenceDetail, extra: sentence);   // SentenceAnalysis

// 라우터
builder: (context, state) => SentenceDetailScreen(sentence: state.extra),

// 받는 쪽 (SentenceDetailScreen)
final Object? sentence;
...
if (data is! SentenceAnalysis) {
  return Scaffold(... MessageView(title: '문장 정보가 없어요'));
}
```

한계:
1. **타입이 `Object?`**: 잘못된 타입을 넘겨도 컴파일러가 못 잡습니다. 앱이 죽지는 않고 "문장 정보가 없어요"가 뜹니다.
2. **딥링크·재시작 시 사라짐**: `extra`는 URL에 들어가지 않고 메모리에만 있습니다. `extraCodec`도 설정하지 않았습니다.
3. **대안(참고)**: 딥링크가 필요해지면 `/detail/:id`처럼 id만 넘기고 화면에서 서버로 다시 읽는 방식이 일반적입니다. 분석 결과는 서버에 7일만 남아서, 단어장 문장(`/vocab/sentences`)부터 적용하기 쉽습니다.

---

## 9. 메모

- **`debugLogDiagnostics: true`**: 모든 이동을 콘솔에 찍습니다. `kDebugMode` 조건 없이 켜져 있습니다.
- **`errorBuilder` 없음**: 정의되지 않은 경로로 가면 go_router 기본 에러 화면이 뜹니다. `/` 경로도 없고 시작 위치는 `initialLocation`이 정합니다.
- **`redirect`는 `ref.read`**: 라우터 함수 안이라 watch할 수 없고, 다시 계산하는 신호는 `refreshListenable`(`authChanged`)이 줍니다.

---

## 10. 새 화면 추가하기

### 10.1 탭 위에 전체화면으로 뜨는 화면 (예: `/settings`)

1. 화면 위젯을 만듭니다. 뒤로 가기가 필요하면 `Scaffold(appBar: AppBar(...))`만 쓰면 됩니다.
2. `RoutePaths`·`RouteNames`에 상수를 추가합니다.
3. `routerProvider`의 최상위 `routes`에 `GoRoute(path:, name:, parentNavigatorKey: _rootNavigatorKey, builder:)`를 추가합니다.
4. 여는 곳에서 `context.pushNamed(RouteNames.xxx)`.

로그인 전에도 열려야 하는 화면이면 `_authRedirect`에서 그 경로를 통과시켜야 합니다. 지금은 스플래시·로그인·약관만 로그인 전에 열립니다.

### 10.2 새 탭 추가 (예: 네 번째 탭 `/profile`)

1. `branches`에 `StatefulShellBranch(navigatorKey: 새 키, routes: [GoRoute(...)])`를 원하는 위치에 추가
2. `RootShell._tabs`의 **같은 위치**에 `_TabSpec` 추가
3. 탭 배지가 필요하면 `RootShell.build`의 `badges: {인덱스: 숫자}`에 추가

### 10.3 (참고) 탭바가 보이는 상태로 탭 안에서 들어가는 하위 화면

Branch의 `GoRoute`에 `routes: [GoRoute(path: 'edit', ...)]`처럼 하위 라우트를 넣고 `parentNavigatorKey`를 생략하면, 그 탭의 Navigator에 쌓여 탭바가 보이는 채로 열립니다. 지금은 이런 화면이 없습니다.
