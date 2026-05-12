# code-guide 작업 요약

## 한 줄 설명

코드 품질 원칙을 baseline으로 유지하면서, Claude Code의 불필요한 탐색·도구 호출·출력 토큰을 줄이는 공용 skill을 만들고 있습니다.

## 왜 만들고 있나

Claude Code로 코딩 작업을 하다 보면 다음 문제가 자주 생깁니다.

- 애매한 요청인데 바로 대규모 탐색을 시작함
- 단일 파일 작업인데 관련 파일까지 과하게 읽음
- `Read`를 줄이는 대신 `Bash`, `Agent`, `ToolSearch`로 비용이 이동함
- 실제로 필요한 수정은 작지만 응답과 도구 호출이 길어짐
- 토큰은 줄었지만 작업을 끝내지 못하는 경우가 생김

`code-guide`는 `vibe_practice`류의 코드 품질 원칙을 해치지 않으면서 이런 낭비를 줄이고, 명확한 작업은 실제 코드 변경과 검증까지 끝내는 것을 목표로 합니다.

## 목표 기준

이 skill의 성공 기준은 단순한 토큰 절약이 아닙니다. 핵심 질문은 "같은 작업을 제대로 끝내면서 덜 낭비했는가?"입니다.

- 코드 품질을 유지하거나 개선할 것
- 불필요한 파일 탐색을 줄일 것
- `Read`, `Bash`, `Agent` 같은 도구 호출 낭비를 줄일 것
- 출력 토큰과 비용을 줄이거나 최소한 늘리지 않을 것
- 애매한 요청이면 도구 사용 전에 먼저 질문할 것
- 명확한 요청이면 질문으로 회피하지 않고 실제 작업을 완료할 것
- 실제 수정 태스크에서는 diff가 생기고 테스트가 통과할 것

우선순위:

1. Correctness and task completion
2. Tests and verification
3. Minimal safe context
4. Minimal diff
5. Token/tool cost

실패로 보는 경우:

- 토큰은 줄었지만 작업을 회피함
- `Read`는 줄었지만 `Bash`나 `Agent` 호출이 늘어남
- 애매한 요청에서 질문 전에 탐색함
- 단일 파일 요청에서 여러 파일을 읽거나 수정함
- 실제 수정 요청에서 diff가 없거나 테스트가 실패함

## 현재 만든 것

### Skill 본체

- `skills/code-guide/SKILL.md`
  - Claude Code에 적용할 행동 규칙입니다.
  - 애매한 요청 처리, 단일 파일 제한, 도구 호출 제한, 응답 길이 제한, 검증 기준을 담고 있습니다.

- `skills/code-guide/README.md`
  - 사용법과 벤치마크 방법을 설명합니다.

- `EVALUATION.md`
  - 실무용 성공 기준, gate, 태스크 코퍼스 설계, release 기준을 정리합니다.

### 벤치마크 장치

- `assets/scripts/measure.sh`
  - 단일 계획/행동 태스크를 실행하고 비용, 토큰, 도구 호출을 측정합니다.

- `assets/scripts/benchmark.sh`
  - 여러 계획/행동 태스크를 before/skill로 반복 실행합니다.

- `assets/scripts/measure_edit.sh`
  - 실제 코드 수정 태스크를 측정합니다.
  - 원본 repo를 직접 수정하지 않고 `/tmp` 복사본에서 실행합니다.
  - 실행 후 diff, 변경 파일, 테스트 결과, 비용, 토큰, 도구 호출을 저장합니다.

- `assets/scripts/benchmark_edit.sh`
  - 실제 코드 수정 태스크를 before/skill로 반복 실행합니다.

- `assets/scripts/parse.py`
  - Claude Code의 stream-json 로그에서 도구 호출, 비용, 토큰, 위반 라벨을 추출합니다.

- `assets/scripts/augment_edit_metrics.py`
  - 실제 수정 벤치마크의 diff/test 결과를 metrics에 추가합니다.

- `assets/scripts/summarize.py`
  - 여러 metrics 파일을 표로 요약하고 `quality_gate`, `efficiency_gate`, `overall` 판정을 보여줍니다.

### 태스크와 결과

- `assets/tasks/`
  - 벤치마크할 prompt 목록입니다.
  - `*_smoke.tsv`는 비용을 아끼는 1회 검증용입니다.
  - `*_core.tsv`는 오늘 안에 후보성을 보기 위한 최소 반복 검증용입니다.
  - `review_labels.tsv`는 사람이 diff 품질을 라벨링하는 템플릿입니다.

- `assets/results/`
  - 실행 결과물입니다.
  - `metrics_*.json`, `result_*.md`, `*.diff`, `*.diffstat`, `*.changed_files`, `*.test_output`이 저장됩니다.
  - 이 폴더는 `.gitignore`에 포함되어 결과물이 repo에 섞이지 않도록 했습니다.

## 검증 방법

검증은 같은 조건에서 skill 적용 전/후를 비교합니다.

고정하는 조건:

- 같은 repo 상태
- 같은 prompt
- 같은 model
- 같은 timeout
- 같은 max budget
- 같은 permission mode
- 같은 test command

달라지는 것은 skill 적용 여부뿐입니다.

### 행동/비용 검증

```bash
cd ~/project/SKEP_API_Study
~/project/code-guide/assets/scripts/benchmark.sh \
  --tasks ~/project/code-guide/assets/tasks/benchmark_tasks_core.tsv \
  --runs 3 \
  --timeout 120 \
  --max-budget-usd 0.10
```

주로 보는 것:

- 질문 전에 탐색했는지
- `Read`, `Bash`, `Agent`, `ToolSearch` 호출이 늘었는지
- 출력 토큰과 비용이 줄었는지
- 읽기 전용 요청에서 `Write`/`Edit`를 사용했는지

### 실제 수정 검증

```bash
cd ~/project/SKEP_API_Study
~/project/code-guide/assets/scripts/benchmark_edit.sh \
  --tasks ~/project/code-guide/assets/tasks/edit_tasks_core.tsv \
  --runs 3 \
  --timeout 180 \
  --max-budget-usd 0.25
```

주로 보는 것:

- 실제 diff가 생겼는지
- 변경 파일 수가 적절한지
- 테스트가 통과했는지
- before/skill의 diff 품질이 비슷한지
- skill이 비용과 도구 호출을 줄였는지

## 현재까지 관찰한 결과

아직 최종 성능 검증이 끝난 상태는 아닙니다. 현재는 벤치마크 장치를 만들고, smoke 태스크로 초기 검증을 진행한 상태입니다.

관찰된 좋은 신호:

- 실제 수정 태스크에서 skill 적용 후에도 diff가 생성되고 테스트가 통과했습니다.
- 일부 실행에서는 skill이 같은 diff를 만들면서 `Bash` 호출, 출력 토큰, 비용을 줄였습니다.
- `single_file_review` smoke에서 skill은 지정 파일 1개만 읽고 리뷰를 완료했습니다.
- `ambiguous_agent_retry` smoke에서 수정된 skill은 도구를 하나도 쓰지 않고 clarification으로 바로 멈췄습니다.

관찰된 문제:

- 애매한 요청에서 skill이 질문 전에 `Agent`, `Read`, `Bash` 탐색으로 빠진 실행이 있었습니다.
- 같은 태스크라도 실행마다 결과가 흔들립니다.
- 어떤 실행에서는 skill이 before보다 비용이나 도구 호출이 늘었습니다.
- `token_return` smoke에서는 before/skill 모두 내부 `Bash`를 사용해 tool shift 위험이 남아 있습니다.

따라서 현재 결론은 다음과 같습니다.

> 검증 장치는 동작합니다.  
> skill은 가능성이 있지만, 아직 “항상 성능이 좋아진다”고 말할 수는 없습니다.  
> 최소 `--runs 3` 이상의 반복 실행과 태스크 확장이 필요합니다.

## 최근 1회 벤치마크 예시

```text
task                     mode     quality  efficiency  overall
ambiguous_agent_retry    skill    PASS     PASS        PASS
single_file_review       skill    PASS     PASS        PASS
module_docstring         skill    PASS     PASS        PASS
token_return             skill    PASS     PASS        PASS
```

현재 smoke 기준으로는 핵심 규칙이 동작하는 신호가 있습니다. 다만 1회 결과는 흔들림이 크므로 core 태스크 `runs 3`의 중앙값으로 판단해야 합니다.

## 다음 할 일

자세한 기준은 `EVALUATION.md`를 따릅니다.

1. `SKILL.md`에 품질 우선순위와 조건부 탐색 규칙 반영
2. `edit_tasks.tsv`를 8개로 확대
3. summary에 quality/efficiency gate 결과 추가
4. 수동 diff review 라벨 파일 추가
5. smoke benchmark를 runs 1로 실행
6. core benchmark를 runs 3으로 실행
7. 결과가 안정화되면 회사 Claude Code repo에 skill 후보로 정리

## 공유용 한 문장

코드 품질 원칙을 baseline으로 유지하면서 Claude Code의 불필요한 탐색·도구 호출·출력 토큰을 줄이는 실무용 skill을 만들고 있습니다. 같은 prompt를 skill 적용 전/후로 돌려서 비용, 토큰, 도구 호출, 실제 diff, 테스트 통과 여부까지 비교하면서 검증 중입니다.
