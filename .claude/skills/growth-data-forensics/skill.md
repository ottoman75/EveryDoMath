---
name: growth-data-forensics
description: "출시된 앱의 실사용 데이터를 조사하고, 답할 수 없는 질문을 계측 공백으로 목록화한다. Firebase Auth·Firestore·Analytics 와 App Store Connect Analytics Report 를 교차 확인한다. 다운로드 수를 확인하자 / 리텐션을 숫자로 보자 / Analytics 에 데이터가 들어오나 / 신규 유입이 있나 / 어떤 이벤트를 심어야 하나 중 하나라도 해당하면 반드시 이 스킬을 쓸 것."
---

# Growth Data Forensics — 말할 수 있는 것과 없는 것을 가른다

작은 앱의 데이터 조사에서 가장 자주 나는 실패는 **없는 데이터로 결론을 내는 것**이다.
이 스킬은 두 목록을 만든다. 두 번째가 더 중요할 때가 많다.

## 1. App Store Connect Analytics Report — 걸어둔 적이 없으면 과거가 없다

Apple 의 다운로드·유지율 원본 데이터는 **보고서 요청을 걸어둔 시점 이후**로만 생성된다.
요청이 없으면 ASC 웹 화면의 요약 그래프만 볼 수 있고 API 로는 아무것도 못 받는다.

먼저 요청이 있는지 본다:

```bash
curl -s -H "Authorization: Bearer $TOKEN" \
  "https://api.appstoreconnect.apple.com/v1/apps/<APP_ID>/analyticsReportRequests" \
  | python3 -m json.tool
```

`total: 0` 이면 그것이 "두 달째 다운로드 수를 모르는" 이유다. 두 종류를 만든다:

| accessType | 용도 | 주의 |
|---|---|---|
| `ONE_TIME_SNAPSHOT` | 과거치 (최대 1년) | 생성에 수 시간~1일 |
| `ONGOING` | 이후 일일 수집 | 장기간 미조회 시 `stoppedDueToInactivity` 로 멈춘다 |

생성 시 `attributes` 에는 `accessType` 만 넣는다. `name` 은 받지 않는다.

받아오는 순서: `analyticsReportRequests` → `reports`(카테고리별) → `instances`(날짜별)
→ `segments`(gzip CSV 의 `url`). `url` 은 단기 서명이라 즉시 받는다.

**스냅샷이 준비되기 전에는 다운로드 수를 숫자로 말하지 않는다.** 기다리지 말고 상태만
기록하고 넘어간다.

## 2. 표본이 작을 때의 규칙

| 규칙 | 이유 |
|---|---|
| n < 30 이면 비율 대신 **원시 개수** | "리텐션 0%" 보다 "33명 중 2일차 복귀 0명" 이 정직하다 |
| 신뢰구간 없이 평균을 말하지 않는다 | n=2 에서 ±20%p 였던 적이 있다 |
| 확신이 없으면 과소를 택한다 | 실제보다 좋게 보이는 쪽이 해롭다 |
| 관측되지 않은 구간은 비워둔다 | 다운로드 수를 다른 지표에서 역산하지 않는다 |

## 3. 리텐션은 계정 타임스탬프로 먼저 본다

Analytics 가 늦게 켜졌으면 과거 리텐션은 없다. 그러나 **Firebase Auth 의
`생성일` 과 `최종 로그인`** 은 계정이 만들어진 때부터 기록돼 있다.

```
생성일 == 최종 로그인  →  한 번 열고 다시 열지 않았다
생성일 <  최종 로그인  →  복귀했다
```

전원이 같으면 2일차 복귀가 0 이라는 **직접 증거**다. 이것은 Analytics 없이도 말할 수 있다.
이 비교를 먼저 하고, Analytics 이벤트는 그 다음에 본다.

## 4. "켰다"로 끝내지 않는다

Analytics 활성화는 이벤트 도착을 보장하지 않는다. 과거에
`GoogleService-Info.plist` 의 `IS_ANALYTICS_ENABLED=false` 때문에 플래그를 코드로
덮어야 했고, 그 전까지 "켰다"고 믿고 있었다.

확인 방법:
- Firebase 콘솔 **실시간(Realtime)** 화면에 이벤트가 들어오는가
- `DebugView` 에 기기가 보이는가
- 확인할 수 없으면 **"수신 미확인"** 으로 적는다. "켜져 있음" 으로 적지 않는다

## 5. 계측 공백을 처방으로 바꾼다

답할 수 없는 질문마다 한 줄을 붙인다:

```markdown
| 질문 | 왜 답할 수 없는가 | 심어야 할 이벤트 | 심을 위치 |
|---|---|---|---|
| 첫 문제를 푼 비율 | 이벤트 없음 | `first_problem_solved` | ResultViewModel |
```

**어디에 무엇을 심을지까지** 특정한다. "계측을 보강하라"는 처방이 아니다.
다만 **코드를 직접 심지는 않는다** — 구현은 구현 에이전트의 몫이다.

## 보안 경계

| 적어도 되는 것 | **적지 않는 것** |
|---|---|
| 집계된 개수, 날짜 분포 | 사용자 UID, 닉네임, 개인정보 |
| 보고서 요청 ID, 상태 | ASC 키·Issuer ID·`.p8` 내용 |
| 쿼리에 쓴 엔드포인트 | Firebase 서비스 계정 키 |

콘솔 로그인이 필요하면 **자격증명을 직접 입력하지 않는다.** 사람이 할 일로 남긴다.
