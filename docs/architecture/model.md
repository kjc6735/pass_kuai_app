# Model

> 2026-12-02 다시 씀. 기기 DB 행 클래스(drift `Word`·`Sentence` 등), `lib/mapper/`, `SyllablesConverter`가 없어지고 모든 모델이 서버 JSON 모델이 됐습니다.
> 참조는 줄번호 대신 `파일경로` + 클래스 이름으로 적습니다.
>
> 관련 문서: [api.md](./api.md) · [repository.md](./repository.md) · [provider.md](./provider.md) · [router.md](./router.md)

모델은 모두 `lib/model/`에 있는 손으로 쓴 불변 클래스입니다. 코드 생성(json_serializable, freezed)은 쓰지 않습니다.

---

## 1. 모델 목록

### 1-1. `analyze_result.dart` — 문장 분석 결과

`POST /analyze/sentence` 응답. `AnalyzeResult → SentenceAnalysis[] → WordAnalysis[] → Syllable[]`로 중첩됩니다.

| 클래스 | 필드 |
|---|---|
| `AnalyzeResult` | `String? analysisId`, `List<SentenceAnalysis> sentences` |
| `SentenceAnalysis` | `sentence`, `translation`, `List<WordAnalysis> words`, `SentenceCorrection? correction`, `List<String> notes`, `SentenceSource? source` + getter `pinyin` |
| `SentenceCorrection` | `sentence`(고친 문장), `reason`, `List<Syllable> syllables` |
| `WordAnalysis` | `text`, `pinyin`, `meaning`, `String? pos`, `List<Syllable> syllables` |
| `Syllable` | `hanzi`, `pinyin`, `int tone` (0은 경성) |

- `AnalyzeResult.fromJson`은 문장마다 `source: AnalysisSentenceSource(analysisId, 번호)`를 붙입니다. 이 값이 있어야 단어장에 저장할 수 있습니다.
- `SentenceAnalysis.pinyin`은 단어 병음을 공백으로 이은 값입니다.
- `notes`는 빈 문자열을 빼고 앞뒤 공백을 지웁니다.

### 1-2. `vocab.dart` — 단어장

| 클래스 | 필드 | 쓰는 곳 |
|---|---|---|
| `SentenceSource` (sealed) | - | 문장이 어디서 왔는지. 저장 요청 body를 정함 |
| `AnalysisSentenceSource` | `analysisId`, `sentenceIndex` | 분석 직후 문장 |
| `SavedSentenceSource` | `sentenceId` | 단어장에서 연 문장 |
| `VocabWord` | `id`, `text`, `pinyin`, `meaning`, `pos?`, `syllables`, `sourceSentence?` | 단어장 단어 목록, **복습 카드**(`StudySession`) |
| `VocabSentence` | `id`, `sentence`, `translation`, `pinyin`, `List<WordAnalysis> words`, `notes` | 단어장 문장 목록, **문장 카드**(`StudySession`) |
| `SaveWordResult` | `VocabWord item`, `bool created` | `POST /vocab/words` 응답 |
| `SaveSentenceResult` | `VocabSentence item`, `bool created`, `bool corrected` | `POST /vocab/sentences` 응답 |

- `VocabWord.toAnalysis()` → `WordAnalysis`
- 받아쓰기 채점은 `dictation_grade.dart`의 `DictationGrade.of(정답, 입력, words:)`. 공백·문장부호를 지우고(`correction_diff.dart`의 `comparableChars`) LCS로 맞춘 뒤(`alignChars`) 순서까지 완전히 같을 때만 `correct`. 글자마다 `CharMark`(ok / moved / wrong)를 붙임. LCS에서 빠졌지만 상대편에 같은 글자가 남아 있으면 `moved`(자리가 바뀐 글자). `written`은 순서와 상관없이 맞게 쓴 글자 수(점수 링), `onlyOrder`는 글자는 다 맞고 순서만 다른 경우. 틀린 단어(최대 3개, 바꿔 쓴 글자·빠뜨림)는 `wrong` 글자만 봄. 서버에는 `correct`/`wrong`만 보냄
- `VocabSentence.fromJson`은 단어를 `position` 순서로 정렬합니다(같은 단어가 두 번 나오는 문장도 순서대로).
- `VocabSentence.toAnalysis()` → `SentenceAnalysis(source: SavedSentenceSource(id))`. 단어장 문장도 분석 결과와 같은 상세 화면을 쓰려고 바꿉니다.

### 1-3. 인증 · 약관 (`auth.dart`, `agreement.dart`)

| 클래스 | 필드 · 역할 |
|---|---|
| `SocialProvider` (enum) | `kakao`·`apple`·`google` + 화면 표시용 `label`. `fromName`으로 서버 문자열에서 변환 |
| `DeleteReason` (enum) | 계정 삭제 이유. 서버로는 `code`, 화면에는 `label` |
| `AuthTokens` | `accessToken`, `refreshToken`, `isValid`(둘 다 비어 있지 않음) |
| `AuthUser` | `id`, `provider`, `agreementsRequired` (`GET /me`) |
| `SocialLoginResult` | `tokens`, `user`, `isNewUser` (`POST /auth/social/:provider`) |
| `RequiredAgreement` | `type`, `version`, `url?`, `agreed` + 화면 제목 `title`, 요청용 `toAgreeJson()` |

### 1-4. 서버의 분석 결과 검증

서버(`pass_kuai_server/src/analyze/analyze-result.validator.ts`)는 LLM 출력을 앱에 주기 전에 검증합니다. 모든 문자열은 앞뒤 공백 제거 후 빈 값 금지(`pos`는 선택), `tone`은 0~4 정수, 문장마다 단어 1개 이상, 길이 상한(원문 1000, 번역 4000, 단어 50, 병음·뜻 200 등)이 있습니다.

검증에 실패하면 `422 { message }`이고, `message`는 한국어라 `friendlyErrorMessage`가 그대로 보여 줍니다.

예전에는 앱 DB의 길이 상한과 맞춰야 했지만, 지금은 앱에 DB가 없어서 서버 상한만 지키면 됩니다.

### 1-5. 그 밖

| 파일 | 내용 |
|---|---|
| `pronunciation_result.dart` | `POST /stt/transcribe` 응답(`PronunciationResult`, `PronunciationComparison`, `SyllableMatch`). 지금 보여 주는 화면 없음 |
| `correction_diff.dart` | 모델이 아니라 함수 `changedSyllableIndexes`. 원문과 고친 문장의 음절을 비교해 바뀐 위치를 찾음(`SentenceFeedback` 컴포넌트가 사용) |

---

## 2. 파싱 규칙 (모든 `fromJson` 공통)

```dart
json['x'] as String? ?? ''                         // 없으면 빈 문자열
json['list'] as List<dynamic>? ?? []               // 없으면 빈 목록
(json['tone'] as num?)?.toInt() ?? 0               // 숫자는 num으로 받아 변환
json['c'] is Map<String, dynamic> ? X.fromJson(...) : null   // 선택 객체
```

- 필드가 빠지거나 `null`이어도 기본값으로 채웁니다. `pos`, `url` 같은 선택 필드만 nullable로 둡니다.
- 예외: 단어장 `id`는 `(json['id'] as num).toInt()`로 **필수**입니다. 삭제·복습 기록에 꼭 필요해서 없으면 바로 실패하게 했습니다.
- 리스트 원소가 Map이 아니면 캐스팅에서 예외가 납니다(관대한 것은 null·누락뿐).

---

## 3. 화면 사이에서 모델 넘기기

| 라우트 | 넘기는 쪽 | `extra` | 받는 쪽 |
|---|---|---|---|
| `sentenceDetail` (`/detail`) | 분석 홈(`SentenceAnalysis`), 단어장(`VocabSentence.toAnalysis()`) | `SentenceAnalysis` | `SentenceDetailScreen`이 `Object?`로 받아 `is SentenceAnalysis`로 검사. 아니면 "문장 정보가 없어요" |

객체를 메모리로 넘기므로 직렬화는 없습니다. 딥링크나 앱 재시작으로 들어오면 `extra`가 없습니다.

**components는 모델을 모릅니다.** `WordRow`, `SentenceRow`(`lib/components/`)는 `text`·`pinyin`·`meaning`·`charColors` 같은 원시값만 받아서, `WordAnalysis`와 `VocabWord` 양쪽에서 같은 컴포넌트를 씁니다.

---

## 4. 메모

1. **`Object?` extra + 런타임 `is` 검사**: 잘못된 타입을 넘겨도 컴파일러가 못 잡습니다.
2. **성조 색은 길이로 방어**: 음절 수와 글자 수가 다르면 색을 포기하고 검은 글자로 보여 줍니다(`_WordRow`, `_CardFace`).
3. **`==`·`hashCode`·`copyWith` 없음**: 화면에서 같은 단어인지 볼 때는 `id`나 `(text, pinyin, meaning)`을 직접 비교합니다(`_WordRowState._match`).

---

## 5. 새 모델 추가

1. `lib/model/<기능>.dart`에 `const` 생성자 + `final` 필드 클래스를 만들고, 필드 이름은 서버 JSON과 같게 씁니다.
2. `factory X.fromJson(Map<String, dynamic> json)`은 2절 규칙을 따릅니다. 꼭 있어야 하는 값(`id` 등)만 필수로 캐스팅합니다.
3. 서버로 보내는 body가 모델에서 나오면 `toJson`보다 용도가 드러나는 이름(`toAgreeJson`처럼)을 씁니다.
4. 파싱 테스트는 `test/vocab_service_test.dart`의 "모델 파싱" 그룹처럼 JSON 맵으로 직접 확인합니다.
