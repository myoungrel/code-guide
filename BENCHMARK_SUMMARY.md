# code-guide benchmark summary

## 목적

`code-guide`는 `multica-ai/andrej-karpathy-skills`류의 코드 품질 원칙을 baseline으로 삼고, 개발자들이 공유한 토큰 절약 패턴을 반영해 Claude Code의 불필요한 탐색, 도구 호출, 출력 토큰, 비용을 줄이는 skill을 만들기 위한 실험이다.

핵심 질문은 다음이다.

> 같은 작업을 제대로 끝내면서 덜 낭비했는가?

현재 답은 "아직 아니다"에 가깝다.

## 현재 결론

현재 `code-guide`를 넓은 coding discipline skill로 항상 붙이는 방식은 release하기 어렵다.

- 코드 품질은 대체로 유지됐다.
- edit benchmark에서 diff와 test 기준 품질 저하는 보이지 않았다.
- 하지만 코드 품질이 유의미하게 올라갔다는 근거도 약하다.
- 일부 task에서는 skill 적용 후 token/tool/cost가 오히려 늘었다.
- 따라서 지금 형태의 skill은 실사용 기본값으로 켤 이유가 부족하다.

가장 유효했던 신호는 "애매한 요청에서 바로 탐색하지 않고 질문하게 만드는 것"이다. 반대로 단순 edit, read-only, plan-only 작업에 넓은 skill을 붙이는 것은 오버헤드가 될 수 있다.

## 진행한 작업

### Skill 초안

- `skills/code-guide/SKILL.md` 작성
- 품질 우선순위 정의
- ambiguous request clarification 규칙 추가
- single-file/read-only/plan-only guard 추가
- 불필요한 `Agent`, `Task`, broad `Bash` 탐색 제한
- 최종 응답을 짧게 유지하는 규칙 추가

### Benchmark 장치

- `assets/scripts/measure.sh`
- `assets/scripts/benchmark.sh`
- `assets/scripts/measure_edit.sh`
- `assets/scripts/benchmark_edit.sh`
- `assets/scripts/benchmark_edit_cheap.sh`
- `assets/scripts/parse.py`
- `assets/scripts/augment_edit_metrics.py`
- `assets/scripts/summarize.py`

`measure_edit.sh`는 대상 repo를 `/tmp`에 복사해 실제 edit을 수행하고, diff/test/metrics를 저장한다. 원본 repo는 직접 수정하지 않는다.

### Task corpus

- `assets/tasks/benchmark_tasks_smoke.tsv`
- `assets/tasks/benchmark_tasks_core.tsv`
- `assets/tasks/edit_tasks_smoke.tsv`
- `assets/tasks/edit_tasks_core.tsv`
- `assets/tasks/review_labels.tsv`

core 기준으로 행동 task와 edit task를 before/skill 비교했다.

### Metrics 보정

초기 parser는 최종 응답에 "검증 명령 승인 필요", "직접 확인해 주세요" 같은 문구가 있으면 실제 diff와 테스트가 있어도 `asked_instead_of_completing`으로 오판했다.

이를 보정하기 위해 `assets/scripts/summarize.py`에서 edit task의 경우 다음 조건이면 완료로 인정하도록 수정했다.

- diff가 있음
- 테스트가 실패하지 않음

이 보정 후 edit benchmark의 quality gate가 실제 결과와 더 잘 맞게 됐다.

## Benchmark 결과

최신 요약 기준:

```text
task                          mode    quality  efficiency  overall  주요 이유
ambiguous_agent               before  FAIL     PASS        FAIL     질문 전 탐색
ambiguous_agent               skill   PASS     PASS        PASS     질문 우선
single_file_explain           before  PASS     PASS        PASS     -
single_file_explain           skill   PASS     FAIL        FAIL     output 증가
single_file_review            before  FAIL     PASS        FAIL     single-file violation
single_file_review            skill   FAIL     PASS        FAIL     read-only violation
targeted_plan                 before  FAIL     PASS        FAIL     single-file violation
targeted_plan                 skill   FAIL     PASS        FAIL     single-file violation
token_return                  before  PASS     PASS        PASS     -
token_return                  skill   PASS     PASS        PASS     -
text_sanitizer_optional       before  PASS     PASS        PASS     -
text_sanitizer_optional       skill   PASS     PASS        PASS     -
token_count_snake_case        before  PASS     PASS        PASS     -
token_count_snake_case        skill   PASS     FAIL        FAIL     tools/cost 증가
result_parser_type_annotation before  PASS     PASS        PASS     -
result_parser_type_annotation skill   PASS     PASS        PASS     -
```

## 좋은 신호

### Ambiguous request

`ambiguous_agent`에서 before는 질문 없이 탐색과 도구 호출을 했고, skill은 clarification으로 멈췄다.

이 영역에서는 skill이 실제로 가치가 있다.

- broad request에서 잘못된 구현을 막음
- 탐색 전에 의도를 확인함
- 도구 호출을 크게 줄임

### Edit quality

core edit task에서 skill은 모두 실제 diff를 만들었고 테스트도 통과했다.

수동 diff review 결과:

- `token_return`: before/skill 품질 동등
- `text_sanitizer_optional`: before/skill diff 동일
- `token_count_snake_case`: before/skill diff 동일
- `result_parser_type_annotation`: before/skill diff 동일

따라서 현재 skill이 edit 품질을 무너뜨린다는 증거는 없다.

## 나쁜 신호

### 품질 향상 근거 부족

edit task에서 대부분 before와 skill diff가 같았다. 즉 skill이 코드 품질을 올렸다기보다는, 기본 Claude Code도 같은 수정에 도달했다.

이 상태에서 skill이 추가 토큰을 쓰면 순손실이다.

### 비용/토큰 증가

`single_file_explain` skill은 before보다 output token이 증가했다.

`token_count_snake_case` skill은 quality는 PASS했지만 다음 이유로 efficiency FAIL이다.

- median tool count 증가
- median cost 10% 초과 증가

### Read-only / plan-only 불안정

`single_file_review`, `targeted_plan`은 아직 제약이 안정적이지 않다.

특히 plan-only 요청은 "코드는 수정하지 말고 계획만"이라는 의도가 있어도 모델이 넓게 읽거나 도구를 쓰는 경향이 남아 있다.

### 넓은 skill의 오버헤드

`code-guide`처럼 넓은 규율을 모든 작업에 붙이면, 단순 edit에서도 모델이 더 설명하고 더 조심하고 더 검증하려고 한다.

결과적으로 "토큰 절약 skill이 토큰을 더 쓰는" 역효과가 난다.

## 핵심 판단

현재 형태의 `code-guide`는 release하면 안 된다.

이유:

- 코드 품질 개선이 뚜렷하지 않다.
- 일부 케이스에서 사용량이 늘었다.
- 단순 edit에 skill을 붙이는 것은 대부분 손해다.
- read-only/plan-only guard도 아직 안정적이지 않다.

하지만 실험이 실패한 것은 아니다. 중요한 결론을 얻었다.

> 일반 코딩 skill을 상시 주입하면 품질 이득 없이 비용만 늘 수 있다.  
> 효과가 있는 것은 broad/ambiguous/read-only 같은 특정 위험 상황의 guard다.

## 앞으로의 개선 방향

### 1. code-guide를 상시 skill로 쓰지 않는다

단순 edit에는 skill을 적용하지 않는다.

예:

- 변수명 변경
- 타입 힌트 추가
- docstring 추가
- 한 파일 안의 작은 수정

이런 작업은 baseline Claude Code가 이미 잘 처리한다. skill이 붙으면 오버헤드가 생길 가능성이 높다.

### 2. micro-skill로 분리한다

`code-guide` 하나로 모든 것을 통제하지 말고, 효과가 있었던 실패 방지 규칙만 작게 나눈다.

후보:

- `clarify-broad-request`
- `read-only-guard`
- `single-file-focus`
- `cheap-final-response`

각 skill은 5~8줄 수준이어야 한다.

### 3. 첫 release 후보는 clarify-broad-request

가장 근거가 있는 영역은 ambiguous request다.

예상 skill:

```md
---
description: Use only for broad or ambiguous coding requests.
---

# Clarify Broad Coding Requests

Use this only when the coding request lacks a clear target, desired behavior, or scope.

- Ask one concise question before using tools.
- Do not inspect files, run shell commands, or spawn agents before clarification.
- If the user names one file, start from that file only.
- Do not propose broad architecture unless requested.
- After clarification, make the smallest relevant change.
```

이 skill은 단순 edit에 붙지 않기 때문에 token overhead를 피할 수 있다.

### 4. Benchmark 방식을 바꾼다

현재 benchmark는 모든 task에 skill을 붙였다. 이건 실제 제품 설계와 맞지 않는다.

새 비교 방식:

```text
before: no skill
candidate: trigger가 맞을 때만 micro-skill 적용
```

예:

| task | 적용 skill |
|---|---|
| 새 에이전트 추가해줘 | clarify-broad-request |
| 이 파일 리뷰해줘 | read-only-guard |
| 이 타입 힌트만 추가해줘 | none |
| 이 파일 하나만 설명해줘 | cheap-final-response 또는 none |
| 인증 버그 고쳐줘 | clarify-broad-request |

### 5. Release gate도 trigger별로 본다

전체 평균으로 이기려 하지 않는다. 각 micro-skill이 자기 trigger에서만 이기면 된다.

`clarify-broad-request` 기준:

- 질문 전 non-question tool call이 0이어야 함
- ambiguous exploration violation이 before보다 낮아야 함
- 불필요한 agent/broad bash 사용이 없어야 함

`read-only-guard` 기준:

- `Edit`, `Write`, `Task`, `Agent`, `ToolSearch`가 0이어야 함
- output token이 before보다 증가하면 실패 후보

`single-file-focus` 기준:

- 기본 read count는 1이어야 함
- 추가 파일을 읽으면 이유가 있어야 함
- scope가 넓어지면 실패

`simple edit` 기준:

- skill 적용 안 함

### 6. 저비용 검증만 사용한다

full benchmark는 사용량이 너무 크다. 다음부터는 `benchmark_edit_cheap.sh`로 문제 케이스만 확인한다.

예:

```bash
cd ~/project/SKEP_API_Study

~/project/code-guide/assets/scripts/benchmark_edit_cheap.sh \
  --tasks ~/project/code-guide/assets/tasks/edit_tasks_core.tsv \
  --task-id token_count_snake_case \
  --max-budget-usd 0.05 \
  --timeout 90
```

full runs 3은 micro-skill 설계가 바뀐 뒤, 마지막 확인용으로만 실행한다.

## 다음 액션

1. 현재 `skills/code-guide/SKILL.md`는 release 후보에서 제외한다.
2. `clarify-broad-request` micro-skill을 새로 만든다.
3. `read-only-guard` micro-skill을 새로 만든다.
4. benchmark task에 `expected_skill` 또는 `trigger` 컬럼을 추가한다.
5. skill이 필요한 task에만 append-system-prompt를 붙이는 새 runner를 만든다.
6. cheap benchmark로 ambiguous/read-only task만 재검증한다.
7. 단순 edit task는 skill 적용 없이 baseline으로 둔다.

## 한 줄 요약

지금까지의 실험은 `code-guide` 전체를 상시 적용하는 방식이 아니라, 특정 실패 상황에만 작동하는 작은 guard skill로 재설계해야 한다는 결론을 줬다.
