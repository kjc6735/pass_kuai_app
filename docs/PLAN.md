# pass_kuai — 진행 계획

> 최종 갱신: 2026-12-06 (Google Play 출시됨. App Store는 2.1 정보 요청에 답하고 다시 제출. "0. 출시 현황" 참고)
> 처음 기획(카메라 분석 MVP)과 실제 구현이 달라진 부분이 있어 새로 썼습니다. 처음 기획에서 정한 결정은 맨 아래 "부록: 처음 기획 기록"에 남겨 두었습니다.

중국어 학습 앱. 중국어 문장을 분석해 번역·단어·병음·성조를 보여 주고, 단어장에 저장해 복습(SRS)합니다.

- 앱: Flutter (iOS / Android), `pass_kuai_app/` — 버전 `1.0.0+4`
- 서버: NestJS + PostgreSQL(Prisma), `pass_kuai_server/` — 소셜 로그인, 약관 동의, LLM(Claude) 분석, STT, 단어장·복습(SRS), 계정 단위 사용량 제한
  - API 목록: 서버 [README](../../pass_kuai_server/README.md) "기능", 개발 서버 Swagger `http://localhost:3000/docs`
  - DB 설계·보관 규칙: [database.md](../../pass_kuai_server/docs/database.md)
- 앱 코드 구조 문서: `docs/architecture/` ([api](architecture/api.md) · [repository](architecture/repository.md) · [model](architecture/model.md) · [provider](architecture/provider.md) · [router](architecture/router.md)). 2026-12-02 서버 전환 기준으로 다시 씀.

---

## 0. 출시 현황 (2026-12-05)

| 스토어 | 버전 | 상태 | 메모 |
|---|---|---|---|
| App Store | 1.0 (빌드 4) | 다시 제출, 심사 대기 (2026-12-06) | 12-05 가이드라인 2.1 정보 요청으로 반려. 심사 메모에 답변과 실기기 녹화 영상을 넣어 다시 제출. 승인되면 자동 출시. 국가: 대한민국. 연령 등급 12+ |
| Google Play | 1.0.0 (4) | 출시됨 (2026-12-05) | 국가: 대한민국. 타겟 연령 만 18세 이상 |
| TestFlight | 빌드 4, 5 | 빌드 4는 내부 테스트 | 빌드 5는 업로드 때 Xcode가 번호를 올린 같은 코드. 쓰지 않음 |
| Play 내부 테스트 | 4 (1.0.0) | 배포됨 | |

### 심사 기다리는 동안
- [ ] 심사 결과 확인 (App Store는 최대 48시간, Play는 보통 7일 이내). 거절되면 사유 보고 고쳐서 다시 제출
- [ ] 심사용 계정 유지 (심사 중에 지우거나 비밀번호를 바꾸면 거절됨)
- 심사용 화면 녹화는 `integration_test/review_demo_test.dart`를 실기기에서 `--dart-define-from-file=config/env.json`으로 돌려서 찍음. 먼저 `--dart-define=DEMO_STEP=logout`으로 로그아웃한 뒤, Apple 로그인으로 새 계정 가입부터 계정 삭제 완료까지 녹화
- [ ] PR #9 머지

### 다음 업데이트 때
- 빌드 번호는 **6 이상**으로 (App Store Connect에 빌드 5가 이미 있음). 예: `1.0.1+6`
- `ITSAppUsesNonExemptEncryption = false`가 Info.plist에 들어가서 다음 빌드부터 수출 규정 질문이 없음 (빌드 4에는 없음)

### 스토어에 입력한 개인정보 답변 (코드 기준, 2026-12-05)
- Apple: 사용자 ID, 제품 상호작용, 기타 사용자 콘텐츠, 기타 데이터. 모두 "앱 기능" 목적, 신원에 연결됨, 추적 안 함. 콘텐츠 권한: 타사 콘텐츠 없음
- 앱·서버에 위치·기기 ID·분석 SDK가 생기면 Apple·Play 답변을 함께 고칠 것

---

## 1. 지금 상태

### 1.1 기능 현황

서버는 1차 범위 대부분이 만들어져 있고, 앱은 아직 예전 구조(기기 토큰 + 기기 DB)입니다. **지금 앱은 서버에 연결해도 동작하지 않습니다**(1.2 참고).

| 기능 | 서버 | 앱 | 비고 |
|---|---|---|---|
| 소셜 로그인 (카카오·Apple·Google) | ✅ `POST /auth/social/:provider` | 🟡 화면·버튼만 | access 30분, refresh 60일(사용할 때마다 회전, 재사용 감지 시 묶음 전체 폐기). 앱에 SDK 없음 |
| 토큰 갱신 · 로그아웃 | ✅ `/auth/refresh`, `/auth/logout` | ❌ | |
| 약관 동의 | ✅ `GET·POST /me/agreements` | ❌ | 이용약관·개인정보·국외 이전·만 14세 이상. 동의 전에는 다른 API가 403 `AGREEMENT_REQUIRED`. 가입 후 7일 동안 동의하지 않은 계정은 정리 |
| 문장 분석 (텍스트 입력) | ✅ `POST /analyze/sentence` | 🟡 호출함 | 최대 1000자. 응답에 `analysisId`(7일 보관)가 오는데 앱이 쓰지 않음 |
| 단어 분석 | ✅ `POST /analyze/word` | ❌ | |
| 문장 상세 (성조 색, 단어 카드, TTS) | - | ✅ | |
| 단어장: 문장/단어 저장·목록·삭제 | ✅ `/vocab/sentences`, `/vocab/words` | ✅ 서버 API | 서버는 `analysisId`가 있어야 저장(서버가 만든 분석 결과만 저장) |
| 복습 (SRS) | ✅ `/me/review/*` | 🟡 단어 카드만 서버 API로 연결 | 모드: 단어 카드·문장 카드·받아쓰기·틀린 것 다시 하기 |
| 문장 카드 · 받아쓰기 | ✅ (복습 API의 모드) | ❌ 화면 없음 | 디자인 시안 있음 |
| 따라 말하기 (발음 비교) | ✅ `POST /stt/transcribe` | ❌ 뺌 | 2026-11-29 하지 않기로 결정. 앱 화면만 삭제하고 `SttRepository`·provider, 서버 API는 남겨 둠. `record` 패키지·마이크 권한은 2026-12-02에 뺌(출시 심사) |
| 내 정보 · 계정 삭제 | ✅ `GET·DELETE /me` | ❌ | 삭제 요청 시 소셜 연결 해제 + 30일 유예 후 삭제. 삭제 이유(선택) 저장 |
| 설정 화면 | - | ❌ | 로그아웃, 약관 보기, 계정 삭제 |
| 사용량 제한 | ✅ 계정 단위 | - | 분당 30회, 하루 200회, 음성 하루 600초, 서버 전체 하루 $2. 하루 사용량은 서버 메모리라 재시작하면 초기화. `GET /me/usage`는 아직 없음 |
| 카메라/사진 분석 | ❌ | ❌ | 출시 후로 미룸 |
| AI 통화 | ❌ | ❌ | 2차 출시. 디자인 시안 있음 |

### 1.2 앱이 지금 서버와 맞지 않는 곳 (고쳐야 동작함)

| # | 문제 | 앱 위치 |
|---|---|---|
| 1 | 서버에 `/auth/device`가 없음. 앱은 토큰이 없으면 이걸 불러서 **모든 API가 실패** | `lib/api/auth_interceptor.dart` |
| 2 | 소셜 로그인 · 토큰 저장(access + refresh) · 401 시 `/auth/refresh` 흐름이 없음 | `lib/screens/login/`, `lib/api/token_storage.dart` |
| 3 | 약관 동의 화면이 없어 새 계정은 API가 403으로 막힘 | 없음 |
| 4 | 분석 응답의 `analysisId`를 버려서 서버 단어장에 저장할 수 없음 | `lib/repository/analyze_repository.dart`, `lib/model/analyze_result.dart` |
| 5 | ~~단어장·복습이 기기 drift DB에 있음~~ → 2026-12-02 서버 vocab·review API로 옮기고 drift 제거 | `lib/repository/vocab_repository.dart`, `lib/repository/review_repository.dart` |

### 1.3 처음 기획에서 바뀐 것

| 처음 기획 | 실제 | 이유 / 메모 |
|---|---|---|
| 사진 → LLM Vision 분석 | 텍스트 입력 → LLM 분석 | 카메라는 출시 후로 미룸(4장 로드맵) |
| 서버리스 프록시 1개 | NestJS 서버 (인증·약관·단어장·복습·사용량 제한·메트릭·검증) | |
| 온디바이스 STT (`speech_to_text`) | 녹음(`record`) → 서버 STT | 2026-11-29 따라 말하기 화면은 뺌 |
| 로그인 없음, 기기 로컬 저장 | 소셜 로그인 필수, 단어장·복습은 서버(계정)에 저장, 앱은 온라인 전용 | 2026-11-20 · 11-21 결정 |
| 아이디+비밀번호 · 이메일 인증 | **소셜 로그인만** (카카오·Apple·Google) | 2026-11-28 확정. 이메일 발송·아이디/비밀번호 찾기·회원가입 화면 없음 |
| `UNIQUE(hanzi)` | 단어 `UNIQUE(word, pinyin, translation)`, 문장 `UNIQUE(sentence)` | 같은 한자라도 병음·뜻이 다르면 다른 단어(行 xíng/háng) |

### 1.4 2026-11-19 앱 정리에서 바뀐 것 (기록)

- **구조**: 이름·위치 정리(`lib/database/`, `lib/mapper/`, repository 메서드 이름 규칙, provider 파일 규칙), `Word` 이름 충돌 해결(`WordAnalysis`)
- **DB 스키마 v4 → v7**: 같은 단어가 두 번 나오는 문장 저장 수정, 단어 순서 보장, 원문 유니크, 깨진 `syllables` 정리
- **저장**: 연타 방지, 문장 저장을 트랜잭션 하나로, 실패하면 스낵바로 안내
- 앱이 온라인 전용으로 바뀌면서 drift DB와 마이그레이션은 없어질 예정입니다. 배포한 적이 없어 기존 사용자 데이터 이전은 필요 없습니다.

---

## 2. 진행 원칙

- **1차 출시 범위**: 디자인 캔버스 '최종' 페이지의 **1~5번 줄 + 7번 줄**입니다.
  - 1~2 소셜 로그인 · 약관 동의
  - 3~4 문장 분석 · 단어장 · 단어 복습 (지금 있는 기능을 로그인·서버 저장에 붙임)
  - 5 복습 모드 · 문장 카드 · 받아쓰기
  - 7 설정 · 계정 삭제 (설정 화면의 "AI 통화" 묶음은 1차에서 뺌)
  - 이것을 완성하면 배포합니다. 그 밖의 기능은 4장 로드맵으로 미룹니다.
  - 캔버스 1~2번 줄에 아이디/비밀번호·회원가입·계정 찾기 시안이 있다면 1차에서 쓰지 않습니다.
- **2차 출시**: 캔버스 **6번 줄(복습 연결 · 문법 카드)** + **8~13번 줄(AI 통화)**. 6번은 AI 통화에서 저장한 표현·문법을 복습하는 화면이라 통화와 함께 냅니다.
- **앱은 온라인 전용**(2026-11-21): 단어장·복습 기록의 원본은 서버, SRS 계산도 서버. 오프라인 복습은 나중([database.md](../../pass_kuai_server/docs/database.md) 7장).
- 개발 중 확인은 **로컬 서버 + 가짜 LLM(`pass_kuai_server/lab/mock-llm`)** 으로 합니다. 실제 Claude를 부르지 않아 사용량이 들지 않습니다.
- 실제 LLM으로 확인하는 건 꼭 필요한 경우만, 최소 건수로 합니다(예: 프롬프트나 서버 검증 규칙을 바꾼 직후 몇 문장).

---

## 3. 지금 할 일 (순서대로)

서버는 1차 범위 API가 대부분 준비되어 있으니, **앱을 서버에 맞추는 것**이 중심입니다.

### Step 1. 인증 연결 (1.2의 1~3번)
- [x] 로그인 상태 provider(`authProvider`: 로그인 여부, `user`, `agreementsRequired`)
- [x] `TokenStorage`를 access + refresh 저장으로 변경
- [x] `AuthInterceptor`: `/auth/device` 자동 발급 제거 → 401이면 `/auth/refresh`, 실패하면 로그인 화면으로. 동시에 여러 401이 와도 refresh는 한 번만
- [x] 소셜 SDK 연동 → `POST /auth/social/:provider`
  - [x] 카카오 (`kakao_flutter_sdk_user`). 키 설정: `KAKAO_NATIVE_APP_KEY` dart-define(앱·Android) + `ios/Flutter/Kakao.xcconfig`(iOS)
  - [x] Apple (`sign_in_with_apple`), Google (`google_sign_in`). Apple 버튼은 지원하는 기기에서만 보임. 실제 기기 확인은 출시 체크리스트에서
  - iOS는 Apple 로그인 필수. Android에서 Apple 버튼을 숨길지 정하기
  - 각 회사 공식 버튼·로고 리소스로 교체 (지금 로그인 화면의 로고는 임시)
- [x] 약관 동의 화면 → `POST /me/agreements` (약관 내용 보기 링크는 아직 없음)
- [x] 라우터 `redirect`: 로그인 안 됨 → 로그인 / 동의 필요 → 약관 / 그 외 → 분석 탭
- 소셜 SDK 없이도 먼저 만들 수 있는 부분(provider·인터셉터·라우터)은 가짜 소셜 토큰으로 구조부터 잡습니다.

### Step 2. 단어장·복습을 서버로 (1.2의 4~5번)
- [x] 분석 결과 모델에 `analysisId` 추가
- [x] 단어장 저장·목록·삭제를 `/vocab/*` API로
- [x] 복습(단어 카드)을 `/me/review/*` API로. 복습 탭 배지는 `GET /me/review/summary`
- [x] drift DB, 로컬 SRS, 관련 테스트 제거
- [x] `docs/architecture/` 다시 쓰기 (`table.md`는 `api.md`로 바꿈)

### Step 3. 남은 화면 (1차 범위)
- [ ] **문장 카드 + 받아쓰기 + 틀린 것 다시 하기** (캔버스 5번 줄, 서버 API 있음). 1차 출시에 넣을지 정하기
- [x] **설정 · 계정 삭제** (캔버스 7번 줄). 각 탭 헤더 오른쪽 위 프로필 아이콘으로 진입. 로그아웃, 약관 보기, 계정 삭제(30일 유예 안내, 삭제 이유 선택)
- [ ] 5장 백로그의 "바로 해도 좋은 것" 중 출시 전에 할 것 고르기

### Step 4. 정해 주셔야 할 것
- [x] 배포한 적이 있나요? → **없음** (2026-11-21). 기기 데이터 이전 필요 없음
- [x] 소셜 로그인 1차 포함 → **넣음** (2026-11-21)
- [x] 단어장·복습 기록 저장 위치 → **서버(계정)** (2026-11-21)
- [x] 로그인 방식 → **소셜 로그인만** (2026-11-28). 이메일 발송 서비스·회원가입 버튼 합치기 질문은 필요 없어짐
- [x] 계정 삭제 유예 → **30일** (서버 `ACCOUNT_DELETION_GRACE_MS`). 개인정보 처리방침 문구와 맞출 것
- [x] 사용량 제한 단위 → **계정 단위** (서버 `src/usage`)
- [x] 개발 환경 → **지금은 로컬에서만 테스트** (2026-11-28). `passkuai.com/api` 배포 설정은 서버 `deploy/`에 있고 Step 5에서 씀
- [x] LLM 사용 제한 → **하루에 한 번(KST 0시) 초기화** (2026-11-28). 이미 구현됨(`UsageService.rollover`, 테스트 있음). 계정당 하루 200회 + 서버 전체 하루 $2
- [x] 하루 사용량 DB 저장 → **나중에** (2026-11-28). 지금은 서버 메모리라 재시작하면 초기화

### Step 5. 출시 범위 완성 후 배포 (마지막) — 2026-12-05 앱 심사 제출까지 진행
1. 아래 "출시 체크리스트" 완료
2. **서버 먼저 배포** → `https://passkuai.com/api/health` 확인 → 실제 LLM으로 문장 몇 개만 분석해 보기
3. 앱 배포 (TestFlight / Play 내부 테스트 → 스토어)
4. 배포 후 지켜보기
   - [ ] LLM 사용량이 한도 안에 있는지 (서버 `usage` 모듈·하루 비용 상한)
   - [ ] 서버 로그 `invalid analyze result` 빈도. 자주 걸리면 정규화 규칙 추가나 형식 오류만 자동 재시도 검토

### 출시 체크리스트
- [x] 앱 아이콘 (`assets/icon/`, `flutter_launcher_icons`)
- [ ] 스플래시 최종본 (iOS는 로고·배경색으로 교체함. Android `launch_background.xml`은 아직 기본값)
- [ ] 하루 사용량 DB 저장 여부 다시 검토 (서버 재시작하면 한도가 초기화됨. 2026-11-28에 "나중에"로 정함)
- [x] 운영 빌드에 `API_URL=https://passkuai.com/api`, `APP_ENV=production` 지정. 없으면 첫 API 호출 때 에러(`Environment.baseUrl`)
  - 빌드: `flutter build appbundle --dart-define-from-file=config/env.json` (2026-12-02 빌드 성공)
  - 도메인은 `passkuai.com`으로 정함 (2026-12-02). `config/env.json`의 `API_URL`을 `https://passkuai.com/api`로 맞춤
- [x] Android 서명(`android/key.properties`). 릴리스 번들이 업로드 키로 서명됨 (2026-12-02)
- [x] iOS 서명·프로비저닝 (팀 자동 서명, 2026-12-03 빌드 4 업로드)
- [x] Android Gradle/AGP 버전 올리기 (Gradle 9.5.0, AGP 9.3.1)
- [ ] `flutter_tts`가 Kotlin Gradle Plugin을 써서 빌드 경고가 남. 지금은 빌드되지만 앞으로 Flutter 버전에서 실패할 수 있으니 플러그인 업데이트 확인
- [x] `version` 정하기 (`pubspec.yaml` `1.0.0+4`). 스토어에 올릴 때마다 `+` 뒤 숫자 올리기. 다음은 6 이상
- [ ] 서버 운영 환경 변수: `JWT_SECRET`, `KAKAO_APP_ID`, `GOOGLE_CLIENT_IDS`, `APPLE_*`, `TERMS_URL`, `PRIVACY_URL`
- [ ] 개인정보 처리방침 + 이용약관 (문장을 서버로 보냄, 국외 이전, 소셜 계정 정보, 계정 삭제 30일 유예). 약관은 노션 공개 페이지, 앱 안에서 열 수 있게
  - 초안 작성됨 (2026-12-01). 빈칸 채우고 공개 → 서버 `TERMS_URL`·`PRIVACY_URL`. 설정 화면 링크는 이 값을 씀
  - 개인정보 처리방침 노션 공개 페이지를 두 스토어에 등록함 (2026-12-05)
- [ ] 앱 안 계정 삭제 동작 확인 (App Store 심사 필수. 심사 메모에 경로 적어 둠: 프로필 → 설정 → 계정 삭제)
- [ ] 소셜 로그인: 각 회사 공식 버튼 리소스 사용, iOS는 Apple 로그인 포함, Apple 계정 삭제 시 연결 해제(서버 구현됨) 동작 확인

---

## 4. 기능 로드맵

| 순서 | 기능 | 내용 | 메모 |
|---|---|---|---|
| 1차 | **소셜 로그인 · 약관 동의** | 카카오·Apple·Google. 처음 실행부터 로그인 필수, 가입 후 약관 동의 | 서버 완료, 앱 작업. 캔버스 1~2번 줄 |
| 1차 | **받아쓰기 + 문장 카드** | 복습 탭에서 모드 선택(단어 카드 / 문장 카드 / 받아쓰기). 받아쓰기는 한국어 뜻만 보고 중국어 입력 → 글자 비교로 채점(LLM 안 씀, 성조 표시 없음). 틀린 문장은 '틀린 것 다시 하기'에 모음 | 서버 완료(모드별 하루 100장, 하루 한 번만 반영, 그만 보기, 틀리면 2단계 내림). 캔버스 5번 줄 |
| 1차 | **설정 · 계정 삭제** | 내 계정, 로그아웃, 약관, 계정 삭제 | 서버 완료. 캔버스 7번 줄. "AI 통화" 묶음은 2차 |
| 2차 | **AI 통화** | 샤오콰이와 실시간 중국어 음성 통화. 내 말은 실시간 받아쓰기, AI 대답 스트리밍, 말풍선마다 한국어 번역. 끝나면 요약·새 표현·문법·내 문장 고쳐 주기. 내 목소리 녹음은 항상 저장(기기+서버), 통화 기록 삭제 시 함께 삭제 | 캔버스 8~13번 줄. 실시간 스트리밍(STT·LLM·TTS) 구조가 새로 필요. 사용량: 계정당 하루 10분, KST 0시 초기화 |
| 2차 | **복습 연결 · 문법 카드** | 통화에서 저장한 단어는 단어 카드 SRS에 합침, 문법은 문법 카드, 고친 문장은 문장 카드·받아쓰기로 | 캔버스 6번 줄 |
| 출시 후 1 | 단어장 성조 색 | 저장 단어 목록에도 성조 색 표시 | |
| 출시 후 2 | 단어장 검색·정렬 | 한자/병음/뜻 검색 | |
| 출시 후 3 | **카메라/사진 분석** | 사진 촬영·선택 → 서버(LLM Vision) → 같은 분석 응답 | 서버 검증·저장 경로 재사용 |
| 나중 | 성조 정밀 채점, 통계/스트릭, 오프라인 복습 | | |

---

## 5. 백로그 (코드 정리 / 남은 위험)

### 바로 해도 좋은 것 (작고 위험 낮음)
| 항목 | 내용 |
|---|---|
| 당겨서 새로고침 | `ref.refresh(provider.future)`로 다시 불러올 때까지 기다리기. 서버 전환 후 단어장·복습 목록에 필요 |
| dispose | `dioProvider`에 `ref.onDispose` |
| 라우터 | `debugLogDiagnostics`를 `kDebugMode`로, `errorBuilder` 추가 |
| `AnalyzeRepository` 응답 타입 | `dio.post<Map<String, dynamic>>` + `?? {}` (`SttRepository`와 같게) |
| `ref` 안 쓰는 Consumer | `VocabScreen`, `_CardView`를 일반 위젯으로 |
| 서버 API 문서 | 서버 README 기능 표에 `POST /analyze/word` 추가 |

drift 관련 항목(검색 데이터 정리, `dbProvider` dispose, 안 쓰는 repository 메서드)은 Step 2에서 drift를 없애면서 같이 사라집니다.

### 알고 있는 위험
| 위험 | 영향 | 대응 |
|---|---|---|
| 서버 검증이 정상 LLM 출력을 막을 수 있음 | 분석 실패(422) | 배포 전 실제 LLM으로 소량 확인, 배포 후 로그 보고 규칙 조정 |
| 분석 결과 7일 보관 | 분석하고 7일 지나면 그 결과로 저장 불가 | 분석 화면에서 바로 저장하는 흐름이라 보통 문제없음. 오래 열어 둔 화면에서 저장 실패 시 안내 문구 필요 |
| 하루 사용량이 서버 메모리에만 있음 | 서버 재시작하면 한도 초기화 | 로컬 테스트 중에는 문제없음. 배포 전에 DB 저장 다시 검토 |
| 원문 비교는 완전 일치 | 공백·문장부호만 다른 문장은 따로 저장됨 | 필요하면 정규화 후 비교 |
| `extra`로 화면에 객체 전달 | 딥링크/재시작 시 "정보 없음" 화면 | 딥링크가 필요해질 때 id 기반 경로로 변경 |
| LLM 사용 제한 | 배포하면 한도 초과 가능 | 출시 범위 완성 + 한도 문제 해결 후 배포 |

---

## 6. 개발 메모

- API 기준은 서버 Swagger(`/docs`, 실제 라우트·DTO에서 생성)입니다. `docs/openapi.yaml`은 처음 설계 문서라 실제와 다를 수 있습니다.
- 서버 상한(`pass_kuai_server/src/constants/analyze.ts` `ANALYZE_RESULT_LIMITS`)과 앱 입력 제한은 서버 기준으로 맞춥니다. 원문 1000자 제한은 서버 DTO와 앱 입력창(`_maxInputLength`)에 있습니다.
- 로컬 실행: 서버 `npm run db:up && npm run db:migrate && npm run start:dev`, 가짜 LLM은 `npm run lab:mock` 후 `ANTHROPIC_BASE_URL=http://localhost:8080`. 앱은 iOS 시뮬레이터 `localhost:3000`, Android 에뮬레이터 `10.0.2.2:3000`, 실제 기기 `--dart-define=API_HOST=<맥의 IP>`.
- 서버 정리 작업: 매일 KST 4시에 7일 지난 분석 결과·쓸 수 없는 refresh token·7일 동안 약관 미동의 계정 삭제, 삭제 예정 계정은 1시간마다 정리.

---

## 부록: 처음 기획 기록

| 항목 | 처음 결정 | 이유 |
|---|---|---|
| 문장 분석 엔진 | LLM API 1회 호출 (번역+단어 분리+병음+성조 통합) | 개별 라이브러리 조립보다 빠른 MVP, 높은 정확도 → **유지** |
| 발음 평가 | 녹음 비교 + STT 글자 일치 | → **뺌** (2026-11-29, 따라 말하기를 하지 않음) |
| 데이터 저장 | 기기 로컬, 로그인 없음 | 백엔드 최소화 → **변경** (소셜 로그인 필수, 단어장·복습은 서버 저장, 앱은 온라인 전용) |
| 로컬 DB | Drift (SQLite) | 타입 안전 쿼리, 마이그레이션, `watch()` → **제거** (2026-12-02, 온라인 전용) |
| API 키 보안 | 앱에 키를 넣지 않고 서버가 보관 | 악용·과금 폭탄 방지 → **유지** (NestJS 서버) |
| 로그인 | (없음) → 아이디/비밀번호 + 이메일 인증 + 소셜 | → **소셜 로그인만** (2026-11-28) |

처음 MVP 범위였던 "카메라 분석"은 출시 후 로드맵에 있습니다. 화면 구조는 하단 탭 3개(분석 / 복습 / 단어장)와 문장 상세입니다([router.md](architecture/router.md)).
