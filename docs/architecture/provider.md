# Provider (Riverpod) 사용 방식

> 2026-12-02 다시 씀. 기기 DB provider(`dbProvider`, DB repository·`SentenceService` provider)를 없앴고, 로그인(`authProvider`)·약관·복습(`reviewRepositoryProvider`) provider를 반영했습니다. `dueCountProvider`는 drift 스트림에서 서버 조회(`FutureProvider`)로 바뀌었습니다.
> 참조는 줄번호 대신 `파일경로` + 이름으로 적습니다.
>
> 관련 문서: [api.md](./api.md) · [repository.md](./repository.md) · [model.md](./model.md) · [router.md](./router.md)

## 0. 버전과 시작점

- `flutter_riverpod: ^2.6.1`. 코드 생성(`@riverpod`)은 쓰지 않고 모든 provider를 `final xxxProvider = ...`로 직접 선언합니다.
- 앱 루트(`lib/main.dart`): `runApp(const ProviderScope(child: App()))`. 앱에서는 `overrides`를 쓰지 않고, 테스트에서만 씁니다.
- `App`은 `ref.watch(routerProvider)`로 라우터를 받습니다([router.md](./router.md)).

### `lib/provider/` 파일 규칙

- **provider 선언만** 둡니다. 클래스 구현은 `lib/repository/`, `lib/service/`에 있습니다.
  - 예외: 상태를 가진 Notifier(`AuthNotifier`, `SavedWordsNotifier`, `SavedSentencesNotifier`, `TodayNotifier`)는 provider와 같은 파일에 둡니다.
- 파일 이름은 `<만드는 것>_provider.dart`.
- 짝이 되는 provider는 한 파일에 둡니다: `dio_provider.dart`(`tokenStorageProvider`·`plainDioProvider`·`dioProvider`), `study_service_provider.dart`(`studyServiceProvider`·`reviewSummaryProvider`·`dueCountProvider`), `today_provider.dart`(`clockProvider`·`todayProvider`), `app_update_provider.dart`(`currentAppVersionProvider`·`requiredUpdateProvider`).

---

## 1. 이 프로젝트에서 쓰는 provider 종류

### 1-1. `Provider<T>`: 객체 하나를 만들어 주입

Dio, repository, service처럼 바뀌지 않는 객체를 만듭니다. 처음 읽을 때 한 번 만들고 계속 같은 인스턴스를 줍니다. 본문의 `ref.watch`로 다른 provider를 받아 생성자에 넣는 것이 이 프로젝트의 의존성 주입입니다.

```dart
// lib/provider/review_repository_provider.dart
final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  return ReviewRepository(dio: ref.watch(dioProvider));
});
```

### 1-2. `AsyncNotifierProvider`: 비동기로 불러온 값 + 바꾸는 메서드

| provider | 상태 | 메서드 |
|---|---|---|
| `authProvider` | `AuthUser?` (null이면 로그아웃) | `loginWithKakao`·`loginWithGoogle`·`loginWithApple`, `reloadUser`, `logout`, `deleteAccount`, `sessionExpired` |
| `savedWordsProvider` | `List<VocabWord>` | `remove(word)` |
| `savedSentencesProvider` | `List<VocabSentence>` | `remove(sentenceId)` |

단어장 목록은 **로그인한 계정 id를 watch**합니다. 계정이 바뀌면 `build()`가 다시 돌아 그 계정의 목록을 서버에서 받고, 로그아웃 상태면 서버에 묻지 않고 빈 목록을 돌려줍니다.

```dart
// lib/provider/saved_words_provider.dart
Future<List<VocabWord>> build() async {
  final userId = ref.watch(authProvider.select((a) => a.valueOrNull?.id));
  if (userId == null) return const [];
  return ref.watch(vocabServiceProvider).fetchWords();
}
```

`select`로 id만 보기 때문에, 같은 계정에서 `reloadUser()`(약관 동의 직후)를 불러도 목록을 다시 받지 않습니다.

`remove`는 **낙관적 삭제**입니다. state에서 먼저 빼고 서버에 삭제를 보낸 뒤, 실패하면 원래 목록으로 되돌리고 `rethrow`합니다.

### 1-3. `FutureProvider.autoDispose`: 한 번 불러오는 값

| provider | 값 | 다시 계산되는 때 |
|---|---|---|
| `reviewSummaryProvider` | 모드별 오늘 복습 수(`ReviewSummary`) | 날짜가 바뀔 때(`todayProvider`), 계정이 바뀔 때, 단어장 단어·문장 목록이 바뀔 때(`savedWordsProvider`·`savedSentencesProvider`), 복습 답을 기록한 뒤(`invalidate`) |
| `dueCountProvider` | 오늘 복습할 단어 + 문장 카드 수 | `reviewSummaryProvider`가 바뀔 때 |
| `agreementsProvider` | 필요한 약관 목록 | 약관 화면·설정 화면이 처음 볼 때, 다시 시도 버튼(`invalidate`) |

```dart
// lib/provider/study_service_provider.dart
final reviewSummaryProvider = FutureProvider.autoDispose<ReviewSummary>((
  ref,
) async {
  ref.watch(todayProvider);
  final userId = ref.watch(authProvider.select((a) => a.valueOrNull?.id));
  if (userId == null) return const ReviewSummary();
  try {
    await Future.wait([
      ref.watch(savedWordsProvider.future),
      ref.watch(savedSentencesProvider.future),
    ]);
  } catch (_) {}
  return ref.watch(studyServiceProvider).fetchSummary();
});

final dueCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final summary = await ref.watch(reviewSummaryProvider.future);
  return summary.cardDue;
});
```

`savedWordsProvider.future`·`savedSentencesProvider.future`를 watch하는 것은 값을 쓰려는 게 아니라 **단어·문장을 저장하거나 지우면 배지를 다시 계산하려는** 것입니다. 단어장 목록을 못 불러와도 배지는 계산하도록 에러는 무시합니다.

다시 계산하는 동안 Riverpod이 이전 값을 들고 있어서 배지가 깜빡이지 않습니다. 화면은 `ref.watch(dueCountProvider).valueOrNull ?? 0`으로 씁니다.

### 1-4. `NotifierProvider.autoDispose`: 시간에 따라 바뀌는 값 (`todayProvider`)

- `clockProvider`: 지금 시각 함수(`DateTime.now`). 테스트에서 바꿔 끼웁니다.
- `TodayNotifier.build()`: 오늘 0시를 state로 두고 다음 자정에 `Timer`를 겁니다(`ref.onDispose`에서 취소).
- `refresh()`: 날짜가 **바뀌었을 때만** state를 갱신하고 타이머를 다시 겁니다.
- 백그라운드에서는 타이머가 늦을 수 있어서, `RootShell`이 `AppLifecycleListener(onResume:)`로 앱 복귀 때마다 `refresh()`를 부릅니다.

서버는 KST 자정 기준이고 `todayProvider`는 기기 시간 자정 기준입니다. 한국에서 쓰면 같고, 다른 시간대여도 "날짜가 바뀌면 서버에 다시 묻는" 신호로만 쓰므로 숫자는 항상 서버 값입니다.

### 1-5. `ref.watch` vs `ref.read`

| 쓰는 곳 | 사용 | 의미 |
|---|---|---|
| 위젯 `build()` | `ref.watch` | 값이 바뀌면 다시 그림 |
| 버튼 콜백, `async` 메서드 | `ref.read` | 지금 값만 한 번 |
| provider 본문, Notifier `build()` | `ref.watch` | 의존 provider가 바뀌면 이 provider도 다시 만들어짐 |
| Notifier 메서드(`remove`, `logout` 등) | `ref.read` | 콜백과 같은 취급 |

예외: `dioProvider`의 `onSessionExpired` 콜백은 `ref.read(authProvider.notifier)`를 씁니다. `authProvider`가 `dioProvider`를 간접으로 watch하므로, 여기서 watch하면 순환이 됩니다.

### 1-6. 화면 상태는 `setState`

분석 결과(`AnalyzeHomeScreen._analyzeResult`), 복습 세션(`StudyScreen._session`), 버튼의 저장 중 상태(`_wanted`, `_syncing`)처럼 한 화면 안에서만 쓰는 값은 provider가 아니라 `setState`로 둡니다.

---

## 2. Provider 의존 그래프

```mermaid
graph LR
  subgraph 인프라
    token[tokenStorageProvider]
    plain[plainDioProvider]
    dio[dioProvider]
    tts[ttsServiceProvider]
    router[routerProvider]
  end

  subgraph 소셜 SDK
    kakao[kakaoLoginServiceProvider]
    google[googleLoginServiceProvider]
    apple[appleLoginServiceProvider]
  end

  subgraph Repository
    authRepo[authRepositoryProvider]
    agreeRepo[agreementRepositoryProvider]
    analyzeRepo[analyzeRepositoryProvider]
    vocabRepo[vocabRepositoryProvider]
    reviewRepo[reviewRepositoryProvider]
    sttRepo[sttRepositoryProvider]
  end

  subgraph Service
    vocabSvc[vocabServiceProvider]
    studySvc[studyServiceProvider]
  end

  subgraph 상태
    auth[authProvider]
    agreements[agreementsProvider]
    savedWords[savedWordsProvider]
    savedSents[savedSentencesProvider]
    clock[clockProvider]
    today[todayProvider]
    due[dueCountProvider]
  end

  token --> dio
  plain --> dio
  dio --> authRepo & agreeRepo & analyzeRepo & vocabRepo & reviewRepo & sttRepo
  plain --> authRepo

  vocabRepo --> vocabSvc
  reviewRepo --> studySvc

  token --> auth
  authRepo --> auth
  kakao & google & apple --> auth

  agreeRepo --> agreements
  auth --> savedWords & savedSents & due
  vocabSvc --> savedWords & savedSents
  clock --> today
  today --> due
  savedWords --> due
  studySvc --> due

  auth --> router
```

`dioProvider` → `authProvider` 방향의 연결(세션 만료 알림)은 `ref.read`라서 그래프에 넣지 않았습니다.

화면 쪽 연결:

```
App .................. watch routerProvider
SplashScreen ......... read authProvider.future (세션 복원 기다리기)
LoginScreen .......... read authProvider.notifier (소셜 로그인) / watch appleLoginServiceProvider.isSupported
AgreementScreen ...... watch agreementsProvider / read agreementRepositoryProvider.agree, authProvider.notifier.reloadUser
RootShell ............ watch dueCountProvider (탭 배지) / 앱 복귀 시 read todayProvider.notifier.refresh
AnalyzeHomeScreen .... read analyzeRepositoryProvider / _DueCard: watch dueCountProvider
SentenceDetailScreen . watch savedWords·savedSentences (저장됨 표시) / read vocabServiceProvider, ttsServiceProvider / invalidate savedWords·savedSentences
VocabScreen .......... watch savedWords·savedSentences / read .notifier.remove, ttsServiceProvider / 당겨서 새로고침 invalidate
StudyScreen .......... read studyServiceProvider, ttsServiceProvider / watch reviewSummaryProvider, savedWordsProvider, savedSentencesProvider / invalidate reviewSummaryProvider
SettingsScreen ....... watch authProvider, agreementsProvider (약관 링크) / read authProvider.notifier.logout
DeleteAccountScreen .. read authProvider.notifier.deleteAccount
```

---

## 3. 로그인 상태 (`authProvider`)

`AuthNotifier`(`lib/provider/auth_provider.dart`)가 로그인 흐름 전체를 맡습니다.

| 메서드 | 하는 일 |
|---|---|
| `build()` | 저장된 토큰이 없으면 `null`. 있으면 `GET /me`로 사용자를 받음. 401이면 토큰을 지우고 `null` |
| `loginWith*()` | 소셜 SDK로 토큰을 받고(취소하면 아무것도 안 함) → `POST /auth/social/:provider` → 토큰 저장 → state를 사용자로 |
| `reloadUser()` | 약관 동의 직후 `GET /me`로 `agreementsRequired`를 갱신 |
| `logout()` | 서버에 refresh 토큰 폐기(실패해도 진행) → 토큰 삭제, 카카오·Google SDK 로그아웃 → state `null` |
| `deleteAccount()` | 처음 로그인한 소셜로 다시 로그인해 본인 확인 → `DELETE /me` → 로그아웃과 같은 정리 |
| `sessionExpired()` | refresh까지 실패했을 때 인터셉터가 부름. state `null` |

state가 바뀌면 라우터가 `ref.listen`으로 알아채고 `redirect`를 다시 돌려 로그인·약관·분석 화면 중 맞는 곳으로 보냅니다([router.md](./router.md) 2절). 단어장 목록과 복습 배지는 계정 id를 watch하므로 함께 다시 불러옵니다.

---

## 4. Provider 목록

| 이름 | 종류 | 파일 | 의존 |
|---|---|---|---|
| `tokenStorageProvider` | `Provider<TokenStorage>` | `dio_provider.dart` | - |
| `plainDioProvider` | `Provider<Dio>` | `dio_provider.dart` | - (인증 없음, `onDispose`에서 close) |
| `dioProvider` | `Provider<Dio>` | `dio_provider.dart` | `tokenStorageProvider`, `plainDioProvider` (+`AuthInterceptor`) |
| `routerProvider` | `Provider<GoRouter>` | `lib/router/router.dart` | `authProvider` (listen) |
| `ttsServiceProvider` | `Provider<TtsService>` | `tts_service_provider.dart` | - (`onDispose`에서 정리) |
| `kakaoLoginServiceProvider` 외 2개 | `Provider<*LoginService>` | `*_login_service_provider.dart` | - |
| `authRepositoryProvider` | `Provider<AuthRepository>` | `auth_repository_provider.dart` | `dioProvider`, `plainDioProvider` |
| `agreementRepositoryProvider` | `Provider<AgreementRepository>` | `agreement_repository_provider.dart` | `dioProvider` |
| `analyzeRepositoryProvider` | `Provider<AnalyzeRepository>` | `analyze_repository_provider.dart` | `dioProvider` |
| `vocabRepositoryProvider` | `Provider<VocabRepository>` | `vocab_repository_provider.dart` | `dioProvider` |
| `reviewRepositoryProvider` | `Provider<ReviewRepository>` | `review_repository_provider.dart` | `dioProvider` |
| `sttRepositoryProvider` | `Provider<SttRepository>` | `stt_repository_provider.dart` | `dioProvider` (지금 쓰는 곳 없음) |
| `vocabServiceProvider` | `Provider<VocabService>` | `vocab_service_provider.dart` | `vocabRepositoryProvider` |
| `studyServiceProvider` | `Provider<StudyService>` | `study_service_provider.dart` | `reviewRepositoryProvider` |
| `authProvider` | `AsyncNotifierProvider<AuthNotifier, AuthUser?>` | `auth_provider.dart` | `tokenStorageProvider`, `authRepositoryProvider`, 소셜 SDK 3개 |
| `agreementsProvider` | `FutureProvider.autoDispose<List<RequiredAgreement>>` | `agreements_provider.dart` | `agreementRepositoryProvider` |
| `savedWordsProvider` | `AsyncNotifierProvider<SavedWordsNotifier, List<VocabWord>>` | `saved_words_provider.dart` | `authProvider`(id), `vocabServiceProvider` |
| `savedSentencesProvider` | `AsyncNotifierProvider<SavedSentencesNotifier, List<VocabSentence>>` | `saved_sentences_provider.dart` | `authProvider`(id), `vocabServiceProvider` |
| `clockProvider` | `Provider<DateTime Function()>` | `today_provider.dart` | - |
| `todayProvider` | `NotifierProvider.autoDispose<TodayNotifier, DateTime>` | `today_provider.dart` | `clockProvider` |
| `reviewSummaryProvider` | `FutureProvider.autoDispose<ReviewSummary>` | `study_service_provider.dart` | `todayProvider`, `authProvider`(id), `savedWordsProvider`, `savedSentencesProvider`, `studyServiceProvider` |
| `dueCountProvider` | `FutureProvider.autoDispose<int>` | `study_service_provider.dart` | `reviewSummaryProvider` |

---

## 5. 화면에서 상태를 갱신하는 방법

1. **의존 provider가 바뀌어 자동으로**: 계정이 바뀌면 단어장·배지, 날짜가 바뀌면 배지, 단어장 단어가 바뀌면 배지
2. **다른 화면에서 저장한 뒤 `invalidate`**: 문장 상세에서 단어·문장을 저장하거나 빼면 `savedWordsProvider`·`savedSentencesProvider`를 invalidate. 복습 답을 기록하면 `reviewSummaryProvider`를 invalidate
3. **당겨서 새로고침**: 단어장의 `RefreshIndicator`가 `ref.invalidate(...)`
4. **Notifier 메서드로 낙관적 업데이트**: `savedWordsProvider.notifier.remove`

---

## 6. 새 provider를 추가할 때

**A. repository·service**: [repository.md](./repository.md) 6절 패턴. 본문에서 `ref.watch(dioProvider)`나 다른 repository provider를 받습니다.

**B. 화면에 보여 줄 목록 + 수정 메서드**: `saved_words_provider.dart` 패턴
1. `AsyncNotifier<List<T>>`를 상속하고, **계정별 데이터면 `build()`에서 `authProvider.select((a) => a.valueOrNull?.id)`를 watch**하고 `null`이면 빈 값을 돌려줌
2. 수정 메서드는 `ref.read`를 쓰고, state를 먼저 바꾼 뒤 실패하면 되돌리고 `rethrow`
3. 다른 곳에서 데이터를 바꾸면 `ref.invalidate(...)`

**C. 한 번 불러오는 값**: `dueCountProvider`·`agreementsProvider`처럼 `FutureProvider.autoDispose`. 다시 계산해야 하는 조건을 본문에서 `ref.watch`로 걸어 둠

**D. 해제가 필요한 객체**: `ref.onDispose(...)` 등록(`ttsServiceProvider`, `plainDioProvider`, `dioProvider`, `routerProvider`)

**E. 시간에 따라 바뀌는 값**: `todayProvider` 패턴. 지금 시각은 `clockProvider`에서 읽어 테스트에서 바꿔 끼울 수 있게 함

**테스트에서 바꿔 끼우기**
- 객체: `xxxProvider.overrideWithValue(fake)`
- 값: `dueCountProvider.overrideWith((ref) async => 1)`
- 로그인 상태: `authProvider.overrideWith(_LoggedInAuth.new)` (`AuthNotifier`를 상속해 `build()`가 사용자를 돌려주게. `test/save_button_debounce_test.dart`)
