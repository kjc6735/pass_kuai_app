# 서버 API와 데이터 위치

> 2026-12-02 작성. 앱이 온라인 전용으로 바뀌면서 기기 DB(drift)를 없앴고, 예전 `table.md`(drift 테이블 스키마)를 이 문서로 바꿨습니다.
> 참조는 줄번호 대신 `파일경로` + 클래스·메서드 이름으로 적습니다.
>
> 관련 문서: [repository.md](./repository.md) · [model.md](./model.md) · [provider.md](./provider.md) · [router.md](./router.md)

---

## 1. 데이터는 어디에 있나

| 데이터 | 위치 | 비고 |
|---|---|---|
| 계정, 약관 동의 | 서버 | 소셜 로그인으로 계정이 생김 |
| 분석 결과 | 서버 (7일 보관, `ANALYSIS_RESULT_RETENTION_MS`) | 앱은 화면 state에만 들고 있음. 저장할 때 `analysisId`로 서버에 가리킴 |
| 단어장(단어·문장) | 서버 (계정별) | |
| 복습 기록(SRS 레벨, 다음 복습일) | 서버 (계정별) | 단어장 행에 같이 들어 있음 |
| access / refresh 토큰 | 기기 `flutter_secure_storage` | `lib/api/token_storage.dart` |

기기에 남는 사용자 데이터는 토큰뿐입니다. 그래서 다른 계정으로 로그인하면 단어장·복습이 그 계정 것으로 바뀌고, 기기를 바꿔도 그대로 이어집니다.

서버 스키마(테이블)는 서버 저장소 `pass_kuai_server/prisma/schema.prisma`를 보세요. 앱은 테이블을 모르고 아래 API의 JSON만 압니다.

---

## 2. 앱이 쓰는 API

base URL은 `Environment.baseUrl`(`lib/config/environment.dart`)입니다.
- `API_HOST`가 있으면 `http://<API_HOST>:3000` (실제 기기에서 맥의 서버에 붙을 때)
- 없으면 `API_URL`
- 둘 다 없으면 개발용 기본값: Android 에뮬레이터 `http://10.0.2.2:3000`, 그 밖 `http://localhost:3000`. 운영 빌드(`APP_ENV=production`)에서는 예외

### 2.1 인증 · 계정

| 메서드 · 경로 | 앱 코드 | 설명 |
|---|---|---|
| `POST /auth/social/:provider` | `AuthRepository.socialLogin` | `provider`는 `kakao`·`google`·`apple`. body `{token, authorizationCode?}`(Apple만 code). 응답 `{accessToken, refreshToken, user, isNewUser}`. **인증 없이** 보내므로 `plainDio` 사용 |
| `POST /auth/refresh` | `AuthInterceptor._freshTokens` | 401을 받으면 한 번만 호출. 실패(401)하면 토큰을 지우고 로그아웃 상태로 |
| `POST /auth/logout` | `AuthRepository.logout` | refresh 토큰 폐기. 실패해도 앱은 로그아웃 진행 |
| `GET /me` | `AuthRepository.me` | `{id, provider, agreementsRequired}`. 앱 시작 시 세션 복원과 약관 동의 직후 |
| `DELETE /me` | `AuthRepository.deleteAccount` | body `{confirm: true, socialToken, authorizationCode?, reason?}`. 소셜 재로그인으로 본인 확인. 서버는 30일 유예 후 삭제 |
| `GET /me/agreements` | `AgreementRepository.status` | 필요한 약관 목록 `{required: [{type, version, url, agreed}]}` |
| `POST /me/agreements` | `AgreementRepository.agree` | `{agreements: [{type, version}]}`. 동의 전에는 다른 API가 403 `AGREEMENT_REQUIRED` |

### 2.2 분석

| 메서드 · 경로 | 앱 코드 | 설명 |
|---|---|---|
| `POST /analyze/sentence` | `AnalyzeRepository.analyzeSentence` | body `{sentence}`(최대 1000자). 응답 `{analysisId, sentences: [...]}`. 서버가 LLM 출력을 검증하고 형식이 틀리면 422 + 한국어 `message` ([model.md](./model.md) 1-4절) |
| `POST /stt/transcribe` | `SttRepository.transcribe` | multipart 녹음 → 발음 비교. **지금 부르는 화면 없음**(2026-11-29 따라 말하기 삭제, 코드만 남김) |

### 2.3 단어장

| 메서드 · 경로 | 앱 코드 | 설명 |
|---|---|---|
| `GET /vocab/words?cursor=` | `VocabRepository.fetchWords` | `{items, nextCursor}`. 한 페이지 기본 200개. 앱은 `nextCursor`가 없을 때까지 모두 받음(`_fetchAll`) |
| `POST /vocab/words` | `VocabRepository.saveWord` | 분석 결과에서: `{analysisId, sentenceIndex, wordIndex}` / 단어장 문장에서: `{sentenceId, position}`. 응답 `{item, created}` |
| `DELETE /vocab/words/:id` | `VocabRepository.deleteWord` | |
| `GET /vocab/sentences?cursor=` | `VocabRepository.fetchSentences` | 단어 목록은 `position` 순서로 정렬해서 씀 |
| `POST /vocab/sentences` | `VocabRepository.saveSentence` | `{analysisId, sentenceIndex}`. 응답 `{item, created, corrected}` |
| `DELETE /vocab/sentences/:id` | `VocabRepository.deleteSentence` | |

저장 규칙(서버가 정함):
- **같은 단어**: 계정 안에서 `(단어, 병음, 뜻)`이 같으면 같은 단어. 다시 저장하면 기존 행을 돌려주고 `created: false`
- **같은 문장**: 계정 안에서 원문이 같으면 같은 문장. 다시 분석해 번역이 달라져도 처음 저장한 행을 씀
- **고친 문장**: 분석 결과에 `correction`이 있으면 서버는 **고친 문장**을 다시 분석해서 저장하고 `corrected: true`를 줌
- **분석 결과 만료**: 분석은 7일 보관이라 그 뒤 저장하면 404. 앱은 "분석한 지 오래돼서 저장할 수 없어요"를 보여 줌(`lib/api/save_error.dart`)
- 분석 결과는 서버가 만든 것만 저장할 수 있습니다. 앱이 단어 내용을 보내지 않고 `analysisId`와 번호만 보내는 이유입니다.

### 2.4 복습

| 메서드 · 경로 | 앱 코드 | 설명 |
|---|---|---|
| `GET /me/review/summary` | `ReviewRepository.fetchSummary` | `{word, sentence, dictation, retry}` 각각 `{due, total}` → `ReviewSummary`. 탭 배지·분석 홈 카드는 `word.due + sentence.due`, 복습 모드 선택 화면은 모드별 `due` |
| `GET /me/review/due?mode=word` | `ReviewRepository.fetchDueWords` | `{items: [{itemType, itemId, level, nextReviewAt, lapses, card}]}`. `card`는 단어장 단어와 같은 모양이라 `VocabWord.fromJson`으로 읽음 |
| `GET /me/review/due?mode=sentence` | `ReviewRepository.fetchDueSentences` | 같은 모양. `card`는 단어장 문장과 같아서 `VocabSentence.fromJson`으로 읽음 |
| `GET /me/review/due?mode=dictation\|retry` | `ReviewRepository.fetchDueDictation(retry:)` | 같은 모양(`level` 없음). 받아쓰기는 오래 안 푼 문장부터, 다시 하기는 오래전에 틀린 문장부터 |
| `POST /me/review/logs` | `ReviewRepository.recordWord`, `recordSentenceCard`, `recordDictation` | `{mode: 'word', itemType: 'word', ...}` 또는 `{mode: 'sentence', itemType: 'sentence', ...}`, `result: 'known'\|'unknown'`. 받아쓰기는 `{mode: 'dictation'\|'retry', itemType: 'sentence', result: 'correct'\|'wrong'}`. 한 항목은 하루에 처음 보낸 결과만 반영 |

복습 규칙(서버 `src/review/srs.ts`, `src/constants/review.ts`):
- 레벨 0~5, 간격 `[0, 1, 3, 7, 14, 30]`일. 알았으면 레벨 +1, 몰랐으면 레벨 −2(최소 0)하고 다음 날
- 날짜 기준은 **KST 자정**
- 같은 단어는 **하루에 한 번만** 반영. 같은 날 다시 보내도 상태가 바뀌지 않아서, 앱은 실패 시 그냥 다시 보냄
- 하루 최대 100개(`REVIEW_DAILY_LIMIT`). `due`는 "오늘 남은 개수"라 이미 복습한 수를 뺀 값

서버에는 복습 제외(`PUT/DELETE /me/review/:mode/:itemId/suspend`)도 있지만 **앱 화면은 아직 없습니다**.

### 2.5 앱 버전

| 메서드 · 경로 | 앱 코드 | 설명 |
|---|---|---|
| `GET /app/version` | `AppVersionRepository.fetch` | `{ios, android}` 각각 `{minVersion, storeUrl}`. **인증 없이** 보내므로 `plainDio` 사용. 앱 버전(`package_info_plus`)이 `minVersion`보다 낮으면 `ForceUpdateScreen`만 보여 줌(`requiredUpdateProvider`, 앱 시작과 앱으로 돌아올 때 확인). 요청이 실패하면 막지 않음. 최소 버전은 서버 환경 변수 `APP_MIN_VERSION_IOS`·`APP_MIN_VERSION_ANDROID`로 정함 |

---

## 3. 에러 처리

모든 인증 API 호출은 `dioProvider`의 `AuthInterceptor`(`lib/api/auth_interceptor.dart`)를 거칩니다.
- 요청마다 `Authorization: Bearer <access>`를 붙임
- 401이면 `/auth/refresh`로 새 토큰을 받아 원래 요청을 **한 번** 다시 보냄. `QueuedInterceptor`라 여러 요청이 동시에 401을 받아도 refresh는 한 번
- refresh도 401이면 토큰을 지우고 `authProvider.sessionExpired()` → 라우터가 로그인 화면으로 보냄

화면 문구는 두 함수가 만듭니다.
- `friendlyErrorMessage`(`lib/api/api_error.dart`): 연결 끊김·시간 초과·상태 코드별 문구. 401·403·422·429·503은 서버가 한국어 `message`를 주면 그대로 씀
- `friendlySaveErrorMessage`(`lib/api/save_error.dart`): 단어장 저장 전용. 출처 없는 문장(`VocabSourceMissingException`), 404(분석 만료)를 따로 안내하고 나머지는 `friendlyErrorMessage`
