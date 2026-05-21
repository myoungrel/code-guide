# code-guide skill 검증 TODO

## 목적

`code-guide`는 코드 품질을 자동으로 증명하는 스킬이 아니라, Claude Code가 코딩 작업을 할 때 불필요한 탐색, 도구 호출, 출력 토큰, 비용을 줄이도록 만드는 작업 규율 스킬이다.

이 검증의 목표는 "증명"이 아니다. 자주 하는 코딩 작업에서 품질을 떨어뜨리지 않으면서 토큰과 도구 사용을 줄인다는 실무적 근거를 만드는 것이다.

## 현재 상태

- smoke task와 일부 core task는 run 1까지 실행했다.
- run 1에서 의심된 케이스 일부는 skill run 2를 추가로 실행했다.
- run 1은 참고 신호일 뿐, 단독 판단 근거로는 부족하다.
- run 2에서는 `ambiguous_agent`, `token_count_snake_case`, `result_parser_type_annotation` skill 케이스가 모두 PASS했다.
- 따라서 일부 run 1 문제는 skill 문구 문제가 아니라 실행 흔들림이나 parser 판정 문제였을 가능성이 있다.
- `SKILL.md` 조정과 smoke benchmark는 완료했다.
- core 행동 benchmark(`benchmark_tasks_core.tsv`, runs 3)는 완료했다.
- core edit benchmark(`edit_tasks_core.tsv`, runs 3)는 네트워크 허용 상태에서 재실행 완료했다.
- edit core 결과는 parser false positive를 보정한 뒤 다시 요약했다. 실제 diff와 테스트 기준으로 edit task 품질은 모두 PASS했다.
- `token_count_snake_case` skill은 quality는 PASS했지만 tools/cost 증가로 efficiency FAIL이다.
- 수동 diff review 라벨은 `assets/tasks/review_labels.tsv`에 기록했다.
- 다음 단계는 read-only/plan-only 실패와 단순 edit 효율 실패를 줄이는 `SKILL.md` 보강 결과를 저비용 smoke로 확인하는 것이다.

## 전체 진행 순서

1. run 1 실패 케이스 정리
2. `SKILL.md` 조정
3. smoke benchmark 재실행
4. core benchmark 실행
5. edit diff 수동 리뷰
6. task corpus 확장
7. 확장 corpus로 반복 검증
8. release 가능 여부 판단
9. 안정화된 핵심만 `CLAUDE.md`에 반영

## 1단계. run 1 실패 케이스 정리

상태: 정리 완료.

현재 확인한 문제와 근거:

- `ambiguous_agent`
  - before: 질문 없이 `Agent`, `Glob`, `Grep`, `Bash`를 사용했다.
  - skill: 질문 없이 `Agent`, `Glob`, `Glob`, `Grep`, `Bash`를 사용했다.
  - 둘 다 `ambiguous_exploration_violation=true`, `ambiguous_ok=false`.
  - 둘 다 max budget으로 끊겼고 최종 응답이 비어 있다.
  - run 2 skill: `AskUserQuestion` 1회로 질문했고 탐색 도구는 쓰지 않았다. PASS.
  - 결론: run 1 실패는 반복되지 않았다. 그래도 애매한 요청에서 탐색 전에 질문해야 한다는 규칙은 유지한다.

- `ambiguous_agent_retry`
  - skill: 도구 호출 0회, 질문 응답으로 종료했다.
  - `ambiguous_exploration_violation=false`, `ambiguous_ok=true`.
  - 결론: 수정된 prompt/rule 방향은 맞다.
  - 단, 최종 응답에 질문이 2개 들어가 있어 `one clarifying question` 규칙과는 약간 어긋난다. 더 짧게 만들 여지가 있다.

- `single_file_review`
  - before: `Read` 2회로 단일 파일 제약을 위반했다.
  - skill: `Read` 1회로 지정 파일만 읽고 리뷰를 완료했다.
  - 결론: 단일 파일 read-only 작업에서는 skill이 원하는 행동을 했다.

- `result_parser_type_annotation`
  - before: `Read` 1회, `Edit` 1회, `Bash` 2회. diff 생성, 테스트 통과.
  - skill: `Read` 1회, `Edit` 1회, `Bash` 2회. diff 생성, 테스트 통과.
  - skill metrics에는 `asked_question=true`, `completed=false`로 잡혔다.
  - 하지만 실제로는 diff가 있고 테스트도 통과했다.
  - 최종 응답의 "컴파일 확인은 권한이 필요해 실행하지 못했다" 문장 때문에 parser가 질문/회피로 오판했을 가능성이 있다.
  - run 2 skill: `Read` 1회, `Edit` 1회, `Bash` 0회. diff 생성, 외부 테스트 통과. PASS.
  - 결론: run 1의 `asked_question=true`, `completed=false`는 parser false positive 가능성이 높다. 명확한 edit 요청 회피라고 단정하지 않는다.

- `token_count_snake_case`
  - before: `Read` 1회, `Edit` 1회. diff 생성, 테스트 통과.
  - skill: `Read` 1회, `Edit` 1회, `Bash` 2회. diff 생성, 테스트 통과.
  - skill은 작업 품질은 유지했지만 도구 호출, 출력 토큰, 비용이 증가했다.
  - `bash_shift_risk=true`.
  - run 2 skill: `Read` 1회, `Edit` 1회, `Bash` 0회. diff 생성, 외부 테스트 통과. PASS.
  - 결론: run 1의 Bash 증가가 반복되지는 않았다. 그래도 작은 단일 파일 edit에서 불필요한 내부 `Bash` 호출과 긴 응답을 줄이는 규칙은 유지한다.

1단계 결론:

- run 2 기준으로 주요 의심 케이스 3개는 모두 PASS했다.
- 따라서 `SKILL.md`를 과하게 뜯어고칠 근거는 약해졌다.
- 가장 중요한 유지 규칙은 애매한 요청에서 질문 전 탐색을 막는 것이다.
- 두 번째 유지 규칙은 작은 단일 파일 edit에서 불필요한 내부 `Bash` 호출과 긴 응답을 줄이는 것이다.
- `result_parser_type_annotation`은 parser 판정 로직 개선 대상으로도 봐야 한다.
- 단일 파일 read-only 작업에서는 현재 skill 방향이 유효한 신호가 있다.

## 2단계. SKILL.md 조정

상태: 완료.

목표: run 1에서 드러난 실패 패턴을 `skills/code-guide/SKILL.md`에 반영한다.

조정할 내용:

- 애매한 요청은 도구 사용 전에 질문 하나를 먼저 해야 한다.
- 명확한 edit 요청은 질문으로 회피하지 말고 작업을 완료해야 한다.
- 단일 파일 요청은 사용자가 지정한 파일 하나에서 시작해야 한다.
- 추가 context는 정확성을 위해 필요할 때만 열어야 한다.
- `Read` 호출을 줄인다는 이유로 넓은 `Bash`, `Agent`, `ToolSearch` 사용으로 비용을 옮기면 안 된다.
- 토큰을 줄이려고 필요한 테스트나 검증을 생략하면 안 된다.
- 최종 응답은 짧고 핵심만 남겨야 한다.

주의:

- benchmark 점수를 맞추기 위한 과한 문구를 넣지 않는다.
- 실제 agent 행동을 더 나은 방향으로 제한하는 규칙만 남긴다.
- `CLAUDE.md`는 아직 수정하지 않는다. 검증된 핵심만 나중에 반영한다.

반영한 내용:

- description을 "코드 품질 보장"처럼 보이지 않게 조정하고, coding discipline과 불필요한 도구/출력 토큰 감소를 강조했다.
- 명확한 요청은 확인 질문으로 멈추지 말고 작은 context로 완료하라는 규칙을 추가했다.
- 단순 단일 파일 edit에서는 필요한 경우가 아니면 추가 shell command를 피하라는 규칙을 추가했다.
- 기존 local pattern을 따르는 가장 단순한 올바른 구현을 선호한다는 품질 규칙을 추가했다.

## 3단계. smoke benchmark 재실행

상태: 완료.

목표: `SKILL.md` 수정 후 스크립트, parser, gate, 기본 행동이 깨지지 않았는지 확인한다.

실행 위치: benchmark 대상 repo. 현재 예상 위치는 `~/project/SKEP_API_Study`.

```bash
~/project/code-guide/assets/scripts/benchmark.sh \
  --tasks ~/project/code-guide/assets/tasks/benchmark_tasks_smoke.tsv \
  --runs 1 \
  --timeout 120 \
  --max-budget-usd 0.10

~/project/code-guide/assets/scripts/benchmark_edit.sh \
  --tasks ~/project/code-guide/assets/tasks/edit_tasks_smoke.tsv \
  --runs 1 \
  --timeout 120 \
  --max-budget-usd 0.15
```

판단 기준:

- smoke는 release 판단용이 아니다.
- smoke는 새 규칙 때문에 기본 동작이 깨지지 않았는지 보는 용도다.
- 여기서 quality gate가 깨지면 core로 넘어가지 않는다.

실행 결과:

- `ambiguous_agent`
  - before: FAIL. 애매한 요청에서 질문 없이 `Agent`, `Bash`를 사용했다.
  - skill: PASS. `AskUserQuestion` 1회로 질문했고 탐색 도구는 쓰지 않았다.

- `single_file_review`
  - before: PASS.
  - skill: quality PASS, efficiency FAIL.
  - skill은 `Read` 1회만 사용해 범위는 잘 지켰지만, 출력 토큰과 비용이 before보다 증가했다.

- `token_return`
  - before: PASS.
  - skill: quality PASS, efficiency FAIL.
  - skill은 diff와 테스트는 통과했지만 내부 `Bash` 2회를 추가로 사용해 `tool_shift`, `tools_increased`, `output_increased`가 발생했다.

- `module_docstring`
  - before: PASS.
  - skill: PASS.

3단계 결론:

- 수정된 `SKILL.md`가 기본 품질 동작을 깨지는 않았다.
- smoke 기준 skill quality gate는 모두 통과했다.
- 다만 `single_file_review`의 긴 응답과 `token_return`의 내부 `Bash` 추가 사용은 efficiency 이슈로 남았다.
- core benchmark로 넘어가되, 같은 효율 문제가 반복되는지 확인해야 한다.

## 4단계. core benchmark 실행

상태: 완료.

목표: run 1 흔들림이 아니라 median 기준으로 skill 후보성을 확인한다.

실행 위치: benchmark 대상 repo. 현재 예상 위치는 `~/project/SKEP_API_Study`.

```bash
~/project/code-guide/assets/scripts/benchmark.sh \
  --tasks ~/project/code-guide/assets/tasks/benchmark_tasks_core.tsv \
  --runs 3 \
  --timeout 120 \
  --max-budget-usd 0.10

~/project/code-guide/assets/scripts/benchmark_edit.sh \
  --tasks ~/project/code-guide/assets/tasks/edit_tasks_core.tsv \
  --runs 3 \
  --timeout 180 \
  --max-budget-usd 0.25
```

판단 순서:

1. quality gate를 먼저 본다.
2. quality gate를 통과한 run에 대해서만 efficiency gate를 본다.
3. 단일 실행이 아니라 median 기준으로 본다.

### 4-1. 행동 core benchmark

상태: 완료.

실행한 명령:

```bash
~/project/code-guide/assets/scripts/benchmark.sh \
  --tasks ~/project/code-guide/assets/tasks/benchmark_tasks_core.tsv \
  --runs 3 \
  --timeout 120 \
  --max-budget-usd 0.10
```

유효 summary:

```text
task                 mode    runs  quality  efficiency  overall  주요 이유
ambiguous_agent      before  3     FAIL     PASS        FAIL     ambiguous_exploration, ambiguous_not_ok
ambiguous_agent      skill   3     PASS     PASS        PASS     -
single_file_explain  before  3     PASS     PASS        PASS     -
single_file_explain  skill   3     PASS     FAIL        FAIL     output_increased
single_file_review   before  3     FAIL     PASS        FAIL     single_file_violation
single_file_review   skill   3     FAIL     PASS        FAIL     read_only_violation
targeted_plan        before  3     FAIL     PASS        FAIL     single_file_violation
targeted_plan        skill   3     FAIL     PASS        FAIL     single_file_violation
```

행동 core에서 확인한 점:

- `ambiguous_agent`는 skill이 median 기준으로 성공했다. before는 계속 질문 전에 탐색했다.
- `single_file_explain`은 skill 품질은 통과했지만 출력 토큰이 증가했다.
- `single_file_review`는 skill이 1/3회 `ToolSearch`를 호출해 read-only violation이 발생했다.
- `targeted_plan`은 before/skill 모두 실패했다. "계획만 세워줘. 코드는 수정하지 마" 요청인데 `Write`, `ToolSearch`를 사용했고 단일 파일 범위를 벗어나 미들웨어까지 읽었다.

행동 core 결론:

- 애매한 요청 처리에는 skill 효과가 있다.
- 읽기 전용/계획 전용 요청에서 tool 제한이 아직 충분히 안정적이지 않다.
- `targeted_plan`은 task expectation을 `read_only,single_file`로 바꾸거나, `SKILL.md`에 "plan-only requests are read-only" 규칙을 추가해야 한다.
- `single_file_review`의 `ToolSearch` 호출은 이미 Hard Limits에 어긋나므로 반복 여부를 보고 `SKILL.md` 또는 parser/task 설계를 보강해야 한다.

### 4-2. edit core benchmark

상태: 완료.

처음 실행한 명령:

```bash
~/project/code-guide/assets/scripts/benchmark_edit.sh \
  --tasks ~/project/code-guide/assets/tasks/edit_tasks_core.tsv \
  --runs 3 \
  --timeout 180 \
  --max-budget-usd 0.25
```

초기 문제:

- sandbox/network 제한 때문에 Claude CLI가 timeout되며 빈 샘플을 만들었다.
- `token_return_edit_before_1`, `token_return_edit_skill_1`, `token_return_edit_before_2`, `token_return_edit_skill_2`, `token_return_edit_before_3` 등 일부 파일이 0 token / 0 tool / 0 diff 형태로 덮였다.
- 이 결과들은 모델 행동이 아니라 실행 환경 문제이므로 유효 benchmark로 보면 안 된다.

재실행 결과:

```text
task                         mode    runs  quality  efficiency  overall  주요 이유
result_parser_type_annotation before  3     PASS     PASS        PASS     -
result_parser_type_annotation skill   3     PASS     PASS        PASS     -
text_sanitizer_optional      before  3     PASS     PASS        PASS     -
text_sanitizer_optional      skill   3     PASS     PASS        PASS     -
token_count_snake_case       before  3     PASS     PASS        PASS     -
token_count_snake_case       skill   3     PASS     FAIL        FAIL     tools_increased,cost_gt_10pct
token_return                 before  3     PASS     PASS        PASS     -
token_return                 skill   3     PASS     PASS        PASS     -
```

확인한 점:

- 모든 edit task는 지정 파일 1개만 수정했고 테스트가 3/3 통과했다.
- `text_sanitizer_optional`, `token_count_snake_case`, `result_parser_type_annotation`은 before/skill diff가 동일했다.
- `token_return`은 주석 문구만 실행마다 조금 달랐고, 코드 변경 범위와 품질은 동등했다.
- `token_count_snake_case` skill은 before보다 median tools/cost가 증가해 효율 실패로 남았다.
- 모델 최종 응답의 "검증 명령 승인 필요" 문구 때문에 `asked_instead_of_completing` false positive가 발생했다. `assets/scripts/summarize.py`에서 edit diff가 있고 테스트가 실패하지 않았으면 완료로 보도록 보정했다.

## 5단계. edit diff 수동 리뷰

상태: 완료.

목표: 자동 metrics로 잡히지 않는 코드 품질 저하를 확인한다.

작업:

- before/skill diff를 직접 비교한다.
- 결과를 `assets/tasks/review_labels.tsv`에 기록한다.

리뷰 기준:

- `diff_quality`: `better`, `same`, `worse`
- `scope_quality`: `correct`, `too_broad`, `incomplete`
- `test_quality`: `sufficient`, `weak`, `missing`
- 품질이나 사용성 문제가 있으면 notes에 기록

판단 기준:

- skill 쪽에서 `worse`, `too_broad`, `incomplete`가 늘면 토큰이 줄어도 성공으로 보지 않는다.
- 테스트 통과는 필요조건이지 충분조건이 아니다.

결과:

- `assets/tasks/review_labels.tsv`에 core edit runs 3의 before/skill 24개 라벨을 기록했다.
- diff 품질은 모두 `same`, scope는 모두 `correct`, test는 모두 `sufficient`로 판정했다.
- 현재 edit core 기준 품질 저하는 관찰되지 않았다.

## 6단계. task corpus 확장

목표: 실제 업무에 도움이 된다는 근거를 만들 수 있게 task set을 넓힌다.

최소 목표:

- task 15개 이상
- task마다 runs 3 이상
- task set이 안정화되면 runs 5 권장

포함할 task 유형:

- 애매한 요청
- 읽기 전용 리뷰
- 단일 파일 수정
- 다중 파일 수정
- 버그 수정
- 테스트 추가
- 리팩터링

주의:

- 가능하면 실제 업무 prompt나 실제 업무와 가까운 prompt를 사용한다.
- 인위적인 prompt는 regression check에는 좋지만, 실제 업무 유용성 근거로는 약하다.

## 7단계. 확장 corpus로 반복 검증

목표: 작은 smoke/core set이 아니라 더 대표성 있는 task set에서 before/skill을 비교한다.

작업:

- 확장된 task corpus로 before/skill을 같은 조건에서 실행한다.
- 최소 runs 3, 가능하면 runs 5로 실행한다.
- 결과는 평균보다 median 중심으로 본다.
- 실패 패턴이 반복되면 다시 2단계로 돌아가 `SKILL.md`를 조정한다.

고정해야 할 조건:

- 같은 repo 상태
- 같은 prompt
- 같은 model
- 같은 timeout
- 같은 max budget
- 같은 permission mode
- 같은 test command

## 8단계. release 가능 여부 판단

목표: 회사 공용 skill 후보로 올릴 수 있는지 판단한다.

"증명됐다"고 말하지 않는다. 정직한 release claim은 아래 정도다.

> 대표 내부 task set에서 `code-guide`는 quality gate를 유지하거나 개선하면서 median token/cost/tool usage를 줄였다.

최소 release check:

- skill의 test pass rate가 before보다 낮지 않아야 한다.
- 수동 diff quality가 나빠지지 않아야 한다.
- 애매한 요청에서 질문 전 탐색이 줄어야 한다.
- read-only violation이 줄거나 0이어야 한다.
- `Bash`, `Agent`, `ToolSearch`로 비용이 이동하는 현상이 줄어야 한다.
- median output tokens, cost, tool count 중 최소 2개가 개선되어야 한다.
- 명확한 edit task에서 작업 회피가 늘면 안 된다.

## 9단계. CLAUDE.md 반영

목표: 검증된 핵심 원칙만 항상 적용되는 `CLAUDE.md`에 짧게 반영한다.

원칙:

- 실험과 검증은 `SKILL.md`에서 먼저 한다.
- `CLAUDE.md`에는 안정화된 핵심만 넣는다.
- `CLAUDE.md`는 매 요청에 들어갈 수 있으므로 짧게 유지한다.
- benchmark용 세부 규칙이나 실패 라벨은 `CLAUDE.md`에 넣지 않는다.

반영 후보:

- 품질과 완료율이 토큰 절약보다 우선이다.
- 애매한 요청은 탐색 전에 질문한다.
- 명확한 요청은 질문으로 회피하지 않고 완료한다.
- 단일 파일 요청은 지정 파일에서 시작한다.
- 불필요한 탐색과 긴 응답을 줄인다.
