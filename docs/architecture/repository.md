# Repository · Service 계층

> 2026-12-02 다시 씀. 기기 DB(drift)와 그 repository 5개(`Sentence`·`Word`·`SentenceWord`·`SavedWord`·`SavedSentence`), `SentenceService`, mapper, 로컬 SRS를 없애고 단어장·복습을 서버 API로 옮겼습니다.
> 참조는 줄번호 대신 `파일경로` + 클래스·메서드 이름으로 적습니다.
>
> 관련 문서: [api.md](./api.md) (서버 API 목록) · [model.md](./model.md) · [provider.md](./provider.md) · [router.md](./router.md)

---

## 1. 역할

| 계층 | 위치 | 하는 일 |
|---|---|---|
| **repository** | `lib/repository/` | HTTP 호출 한 번 + JSON을 모델로 바꾸기. 상태를 갖지 않음 |
| **service** | `lib/service/` | 여러 호출을 묶거나 규칙을 더함(저장 전 출처 검사 등), 소셜 SDK 감싸기 |
| **provider** | `lib/provider/` | 위 객체를 만들어 주입하고, 화면 상태(목록·로그인 상태)를 들고 있음 ([provider.md](./provider.md)) |

모든 repository는 `Dio`를 받는 서버 API repository입니다. 기기 DB repository는 없습니다.

공통 규칙:
- 필드 `final Dio dio;`, 생성자 `({required this.dio})`
- 응답은 `Model.fromJson(...)`으로 바꿔 돌려주고, 에러는 잡지 않고 그대로 던짐. 화면이 `friendlyErrorMessage`로 문구를 만듦([api.md](./api.md) 3절)
- 인증이 필요한 호출은 `dioProvider`의 Dio(토큰 자동 첨부 + 401 시 refresh)를 씀. 로그인처럼 토큰 없이 부를 것만 `plainDioProvider`를 씀

---

## 2. Repository 목록

| 클래스 | 파일 | provider | 메서드 → API |
|---|---|---|---|
| `AuthRepository` | `lib/repository/auth_repository.dart` | `authRepositoryProvider` (`dio` + `plainDio`) | `socialLogin` → `POST /auth/social/:provider` (plainDio) · `me` → `GET /me` · `logout` → `POST /auth/logout` · `deleteAccount` → `DELETE /me` |
| `AgreementRepository` | `lib/repository/agreement_repository.dart` | `agreementRepositoryProvider` | `status` → `GET /me/agreements` · `agree` → `POST /me/agreements` |
| `AnalyzeRepository` | `lib/repository/analyze_repository.dart` | `analyzeRepositoryProvider` | `analyzeSentence` → `POST /analyze/sentence` |
| `VocabRepository` | `lib/repository/vocab_repository.dart` | `vocabRepositoryProvider` | `fetchWords`·`fetchSentences` → `GET /vocab/*` (페이지를 끝까지) · `saveWord`·`saveSentence` → `POST /vocab/*` · `deleteWord`·`deleteSentence` → `DELETE /vocab/*/:id` |
| `ReviewRepository` | `lib/repository/review_repository.dart` | `reviewRepositoryProvider` | `fetchSummary` → `GET /me/review/summary` · `fetchDueWords`/`fetchDueSentences` → `GET /me/review/due?mode=word\|sentence` · `fetchDueDictation(retry:)` → `GET /me/review/due?mode=dictation\|retry` · `recordWord`/`recordSentenceCard`/`recordDictation` → `POST /me/review/logs` |
| `AppVersionRepository` | `lib/repository/app_version_repository.dart` | `appVersionRepositoryProvider` (`plainDio`) | `fetch(ios:)` → `GET /app/version` |
| `SttRepository` | `lib/repository/stt_repository.dart` | `sttRepositoryProvider` | `transcribe` → `POST /stt/transcribe` (multipart). **지금 부르는 곳 없음** |

### 메서드 이름 규칙

| 접두어 | 의미 | 예 |
|---|---|---|
| `fetch*` | 서버에서 조회 | `fetchWords`, `fetchDueWords`, `fetchSummary` |
| `save*` | 단어장에 추가 (중복이면 기존 행 + `created: false`) | `saveWord`, `saveSentence` |
| `delete*` | 삭제 | `deleteWord`, `deleteSentence`, `deleteAccount` |
| `record*` | 결과 기록 | `recordWord` |
| 그 밖 | API 이름 그대로 | `socialLogin`, `me`, `logout`, `status`, `agree`, `analyzeSentence`, `transcribe` |

### 세부 동작

**`VocabRepository.saveWord(source, wordIndex)`**: 단어 내용은 보내지 않고 "어디서 왔는지"만 보냅니다. 서버가 저장해 둔 분석 결과에서 단어를 꺼내 저장합니다.
- `AnalysisSentenceSource` (분석 직후) → `{analysisId, sentenceIndex, wordIndex}`
- `SavedSentenceSource` (단어장에서 연 문장) → `{sentenceId, position: wordIndex}`

**`VocabRepository._fetchAll`**: `nextCursor`가 `null`이 될 때까지 다음 페이지를 불러 하나의 목록으로 합칩니다(한 페이지 200개).

**`ReviewRepository.fetchDueWords`**: 응답 `items[].card`를 `VocabWord.fromJson`으로 읽습니다. `card.id`가 `itemId`와 같아서 기록할 때 `word.id`를 그대로 씁니다.

---

## 3. Service 목록

| 클래스 | 파일 | 주입받는 것 | 하는 일 |
|---|---|---|---|
| `VocabService` | `lib/service/vocab_service.dart` | `VocabRepository` | 목록 조회·삭제는 그대로 넘김. `saveWord`·`saveSentence`는 문장에 `source`가 없으면 `VocabSourceMissingException`. `saveSentence`는 이미 단어장 문장(`SavedSentenceSource`)이면 요청 없이 `null` |
| `StudyService` | `lib/service/study_service.dart` | `ReviewRepository` | `start()`/`startSentences()`/`startDictation(retry:)` → 오늘 복습할 단어·문장으로 `StudySession` 생성 · `fetchSummary()` · `record(wordId, correct:)` · `recordSentence(sentenceId, correct:)` · `recordDictation(sentenceId, correct:, retry:)` |
| `StudySession<T>` | 같은 파일 | - | 복습 한 번의 메모리 큐(`T`는 `VocabWord` 또는 `VocabSentence`). 답하면 앞에서 빼고 `known`/`unknown`을 셈. 몰랐던 카드도 이번 세션에서는 다시 나오지 않음(서버가 다음 날로 잡음) |
| `KakaoLoginService` · `GoogleLoginService` · `AppleLoginService` | `lib/service/*_login_service.dart` | - | 각 SDK로 로그인해 서버에 보낼 토큰을 받음. 사용자가 취소하면 `null`, 실패하면 `LoginException`(`lib/service/login_exception.dart`) |
| `TtsService` | `lib/service/tts_service.dart` | - | `flutter_tts`로 중국어(zh-CN) 읽기 |

로그인 흐름(토큰 저장, 세션 복원, 로그아웃, 계정 삭제)은 service가 아니라 `AuthNotifier`(`lib/provider/auth_provider.dart`)에 있습니다([provider.md](./provider.md) 3절).

---

## 4. 화면에서 데이터에 접근하는 경로

1. **service를 거침**: 단어·문장 저장(`vocabServiceProvider`), 복습(`studyServiceProvider`)
2. **Notifier를 거침**: 단어장 목록과 삭제(`savedWordsProvider`, `savedSentencesProvider`), 로그인·로그아웃·계정 삭제(`authProvider`)
3. **repository 직접 호출**: 분석(`analyzeRepositoryProvider`), 약관 동의(`agreementRepositoryProvider`). 호출 한 번이라 service를 두지 않음

---

## 5. 데이터 흐름 예시

### 예시 A: 문장 분석 → 단어·문장 저장

```
AnalyzeHomeScreen._analyze
  └ AnalyzeRepository.analyzeSentence → POST /analyze/sentence
     → AnalyzeResult (문장마다 source = AnalysisSentenceSource(analysisId, 번호))
     화면 state에만 보관
  └ 문장 탭 → pushNamed(sentenceDetail, extra: SentenceAnalysis)

SentenceDetailScreen
  ├ 문장 저장 버튼 (_SaveSentenceButtonState._sync)
  │    vocabService.saveSentence → POST /vocab/sentences
  │    created / corrected에 따라 "저장했어요" / "이미 있어요" / "고친 문장으로 저장했어요"
  │    끝나면 invalidate(savedSentencesProvider)
  └ 단어 + 버튼 (_WordRowState._sync)
       vocabService.saveWord(문장, 단어 번호) → POST /vocab/words
       끝나면 invalidate(savedWordsProvider) → dueCountProvider도 다시 계산
```

버튼은 누르는 즉시 체크 상태로 바뀌고, 요청은 하나씩 보냅니다. 저장 중에 여러 번 누르면 요청이 끝난 뒤 **마지막으로 원한 상태**(`_wanted`)에 맞춰 한 번 더 저장하거나 뺍니다. 실패하면 원래 상태로 되돌리고 스낵바를 띄웁니다.

단어장에서 문장을 열면 `VocabSentence.toAnalysis()`가 `SavedSentenceSource(sentenceId)`를 붙여 같은 상세 화면을 씁니다. 이 화면에서 단어를 저장하면 `{sentenceId, position}`으로 보냅니다.

### 예시 B: 복습

```
reviewSummaryProvider → studyService.fetchSummary → GET /me/review/summary
  복습 모드 선택 화면(단어 카드·문장 카드 숫자)이 watch
  dueCountProvider = word.due + sentence.due → 탭 배지, 분석 홈 카드
  ↓
StudyScreen._start(mode)
  word     → studyService.start          → GET /me/review/due?mode=word     → StudySession<VocabWord>
  sentence → studyService.startSentences → GET /me/review/due?mode=sentence → StudySession<VocabSentence>
  ↓
StudyScreen._answer
  session.answer() (화면은 바로 다음 카드)
  단어 → studyService.record / 문장 → studyService.recordSentence → POST /me/review/logs
    실패하면 한 번 더, 그래도 실패하면 "다음에 다시 나와요" 스낵바
  invalidate(reviewSummaryProvider)
```

---

## 6. 새 repository를 추가할 때

1. `lib/repository/foo_repository.dart`
   ```dart
   class FooRepository {
     final Dio dio;

     FooRepository({required this.dio});

     Future<Foo> fetchFoo() async {
       final res = await dio.get<Map<String, dynamic>>('/foo');
       return Foo.fromJson(res.data ?? const {});
     }
   }
   ```
2. `lib/provider/foo_repository_provider.dart`에 provider만
   ```dart
   final fooRepositoryProvider = Provider<FooRepository>((ref) {
     return FooRepository(dio: ref.watch(dioProvider));
   });
   ```
3. 규칙을 더하거나 여러 호출을 묶어야 하면 `lib/service/`에 service를 두고, 화면 상태가 필요하면 `AsyncNotifier`를 만듦([provider.md](./provider.md) 6절)
4. 테스트
   - 요청 모양과 응답 파싱: `test/review_repository_test.dart`처럼 `HttpClientAdapter`를 가짜로 바꿔 끼운 `Dio`로 확인
   - service와 화면: `test/vocab_service_test.dart`, `test/save_button_debounce_test.dart`처럼 repository·service를 `Fake`로 바꿔 끼움
