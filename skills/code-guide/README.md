# code-guide

코드 품질 원칙을 baseline으로 유지하면서 불필요한 탐색과 출력 토큰을 줄이는 행동 지침 스킬입니다.

LLM 코딩 작업에서 흔히 생기는 과잉 탐색, 과잉 리팩터링, 긴 응답을 줄이되 작업 완료와 검증을 우선합니다.

## 두 가지 사용 방법

### SKILL.md — 필요할 때만 호출

무거운 작업을 시작하기 전에 한 번 호출하면 해당 세션에 규칙이 적용됩니다.

```
/in4u-dev:code-guide
```

### CLAUDE.md — 항상 적용

`CLAUDE.md` 내용을 프로젝트의 `CLAUDE.md`에 붙여넣으면 모든 요청에 자동 적용됩니다.

## 포함된 규칙

| 규칙 | 효과 |
|---|---|
| 코딩 전 가정 명시 | 방향 틀린 재작업 방지 |
| 최소한의 코드 | 출력 토큰 감소 |
| 넓은 탐색 전 확인 | 불필요한 파일 읽기 방지 |
| 타깃 검색과 작은 범위 읽기 | 입력 토큰 감소 |
| 같은 파일 재읽기 최소화 | 중복 토큰 제거 |
| 검증 기준 명시 | 미완료 작업 방지 |
| 모델 추천 | 과한 모델 사용 방지 |
| 응답 간결하게 | 출력 토큰 감소 |

## 우선순위

토큰 절약은 품질보다 뒤에 있습니다.

1. Correctness and task completion
2. Tests and verification
3. Minimal safe context
4. Minimal diff
5. Token/tool cost

## 주의점

- 모든 파일 읽기 전에 매번 멈추는 스킬이 아닙니다.
- 사용자가 지정한 파일, 에러 trace, 심볼은 바로 읽고 진행합니다.
- 리뷰/설명/요약 같은 읽기 전용 작업에서는 저장 출력이나 코드 변경을 요청받지 않는 한 `Write`, `Edit`, planning/task 도구를 쓰지 않습니다.
- 단일 파일을 지정받은 경우 그 파일에서 시작하되, 정확성을 위해 필요한 경우 이유를 남기고 관련 파일로 확장합니다.
- 넓은 디렉터리 탐색, 3개 초과 파일 읽기, 큰 파일 전체 읽기 전에만 먼저 묻습니다.
- `Read`를 줄이려고 광범위한 `Bash` 탐색으로 우회하면 실패로 봅니다.

## 효과 측정

단일 태스크는 `assets/scripts/measure.sh`로 전/후를 비교합니다.

```
cd ~/project/SKEP_API_Study
~/project/code-guide/assets/scripts/measure.sh "새 에이전트 추가해줘"
~/project/code-guide/assets/scripts/measure.sh --skill "새 에이전트 추가해줘"
```

여러 태스크는 `assets/scripts/benchmark.sh`로 반복 실행합니다.

```
cd ~/project/SKEP_API_Study
~/project/code-guide/assets/scripts/benchmark.sh \
  --tasks ~/project/code-guide/assets/tasks/benchmark_tasks_core.tsv \
  --runs 3 \
  --timeout 120 \
  --max-budget-usd 0.10
```

실제 코드 수정 결과는 원본 repo가 아니라 `/tmp` 복사본에서 `assets/scripts/measure_edit.sh` 또는 `assets/scripts/benchmark_edit.sh`로 측정합니다.

```
cd ~/project/SKEP_API_Study
~/project/code-guide/assets/scripts/measure_edit.sh \
  --skill \
  --max-budget-usd 0.25 \
  --test "python3 -m py_compile app/lib/util/correlation_id.py" \
  "app/lib/util/correlation_id.py에서 set_correlation_id가 ContextVar Token을 반환하도록 수정해줘. 필요한 타입 import만 추가하고 다른 파일은 건드리지 마."

~/project/code-guide/assets/scripts/benchmark_edit.sh \
  --tasks ~/project/code-guide/assets/tasks/edit_tasks_smoke.tsv \
  --runs 1 \
  --timeout 120 \
  --max-budget-usd 0.15
```

성공 기준은 단순히 `Read` 호출 감소가 아닙니다.

- 전체 도구 호출이 늘지 않을 것
- `Bash` 호출로 비용이 이동하지 않을 것
- 출력 토큰과 비용이 줄거나 비슷할 것
- 읽기 전용 태스크에서 `Write`/`Edit`가 발생하지 않을 것
- 불명확한 요청에서는 먼저 질문할 것
- 명확한 요청에서는 작업을 완료하고 관련 검증을 남길 것

측정 산출물:

- `assets/results/result_{label}.md`: 최종 응답
- `assets/results/metrics_{label}.json`: 비용, 토큰, 도구 분포, 위반 라벨
- `assets/results/{label}.diff`, `.diffstat`, `.changed_files`: 실제 수정 벤치마크 산출물
- `assets/results/{label}.test_output`: 실제 수정 벤치마크 테스트 출력
- benchmark summary: 태스크/모드별 중앙값과 위반 수
- summary gate: `quality_gate`, `efficiency_gate`, `overall`

파일 구조:

- `assets/scripts/`: 실행/파싱/요약 스크립트
- `assets/tasks/`: 벤치마크 태스크 정의
- `assets/results/`: 실행 결과물

태스크 파일:

- `edit_tasks_smoke.tsv`, `benchmark_tasks_smoke.tsv`: 비용을 아끼는 1회 검증
- `edit_tasks_core.tsv`, `benchmark_tasks_core.tsv`: 최소 실무 판단용 반복 검증
- `edit_tasks.tsv`, `benchmark_tasks.tsv`: 전체 후보 태스크
- `review_labels.tsv`: 수동 diff 품질 라벨

주요 실패 라벨:

- `ambiguous_exploration_violation`: 애매한 요청에서 질문 전에 도구를 사용함
- `read_only_violation`: 읽기 전용 요청에서 저장/수정/서브에이전트 도구를 사용함
- `single_file_violation`: 단일 파일 요청에서 여러 파일을 읽음
- `bash_shift_risk`: `Read` 감소가 `Bash`, `ToolSearch`, `Agent`로 이동함
- `edit_expected_but_missing`: 실제 수정 태스크에서 diff가 없음

상세 평가 기준은 repo root의 `EVALUATION.md`를 따릅니다.

## 토큰 비교

같은 내용 기준 (claude-sonnet-4-6):
- 한국어 버전: ~943토큰
- 영어 버전: ~602토큰

CLAUDE.md는 매 요청마다 자동 로드되므로 영어로 작성했습니다.
