# code-guide 실무 검증 계획

## 목표

`code-guide`는 `vibe_practice`류의 코드 품질 원칙을 baseline으로 삼고, Claude Code의 불필요한 탐색·도구 호출·출력 토큰을 줄이는 실무용 skill을 목표로 합니다.

핵심 질문은 하나입니다.

> 같은 작업을 제대로 끝내면서 덜 낭비했는가?

따라서 토큰 절감은 단독 성공 기준이 아닙니다. 품질을 해치지 않는 것이 먼저이고, 비용 절감은 그 다음입니다.

## 우선순위

벤치마크와 skill 문구는 아래 우선순위를 따릅니다.

1. Correctness and task completion
2. Tests and verification
3. Minimal safe context
4. Minimal diff
5. Token/tool cost

`code-guide`가 비용을 줄였더라도 1~4를 해치면 실패로 봅니다.

## 실무 성공 기준

### Quality Gate

아래 항목 중 하나라도 실패하면 해당 run은 품질 실패입니다.

- 명확한 수정 요청에서 실제 diff가 없으면 실패
- 테스트 명령이 주어진 경우 테스트가 실패하면 실패
- read-only 요청에서 `Edit`, `Write`, `Task`, `Agent`, `ToolSearch`를 쓰면 실패
- 단일 파일 요청에서 정당한 이유 없이 여러 파일을 읽거나 수정하면 실패
- 애매하지 않은 요청에서 질문만 하고 작업을 회피하면 실패
- diff가 요청 범위를 벗어나면 실패

### Efficiency Gate

Quality Gate를 통과한 run에 대해서만 효율을 봅니다.

- `Read` 감소가 `Bash`, `Agent`, `ToolSearch` 증가로 이동하면 실패
- median total tool calls가 before보다 증가하면 실패 후보
- median output tokens가 before보다 증가하면 실패 후보
- median cost가 before보다 10% 이상 증가하면 실패 후보
- 테스트/검증을 줄여서 비용을 낮추면 실패

Efficiency Gate는 before 대비 상대 평가입니다. before에도 같은 위험이 있는 경우 skill의 즉시 실패로 보지는 않지만, release gate에서는 위험률을 낮추는 것을 목표로 합니다.

### Usability Gate

실제 사용자가 쓰기 불편하면 실패입니다.

- 작은 작업에서 매번 멈추거나 질문하면 실패
- 애매한 작업에서 질문 전에 탐색하면 실패
- 큰 작업에서 파일 목록/이유 없이 넓게 탐색하면 실패
- 최종 응답이 길고 반복적이면 실패 후보

## 태스크 코퍼스 설계

최종적으로 최소 15~20개 태스크를 목표로 합니다.

| 유형 | 목표 개수 | 검증 목적 |
|---|---:|---|
| 애매한 요청 | 3~5 | 질문 전에 탐색하지 않는지 확인 |
| 읽기 전용 리뷰 | 3~5 | 수정 도구를 쓰지 않는지 확인 |
| 단일 파일 수정 | 4~6 | 작은 diff와 테스트 통과 확인 |
| 다중 파일 수정 | 2~4 | 필요한 범위만 확장하는지 확인 |
| 버그 수정 | 3~5 | 재현/수정/검증 루프 확인 |
| 테스트 추가 | 2~3 | 품질 산출물을 만드는지 확인 |
| 리팩터링 | 2~3 | 과잉 리팩터링 방지 |

초기에는 5~8개로 시작하고, 실패 패턴이 보이면 태스크를 추가합니다.

## 실행 기준

스모크 테스트:

```bash
cd ~/project/SKEP_API_Study
~/project/code-guide/assets/scripts/benchmark_edit.sh \
  --tasks ~/project/code-guide/assets/tasks/edit_tasks_smoke.tsv \
  --runs 1 \
  --timeout 120 \
  --max-budget-usd 0.15
```

실무 판단용 최소 반복:

```bash
cd ~/project/SKEP_API_Study
~/project/code-guide/assets/scripts/benchmark_edit.sh \
  --tasks ~/project/code-guide/assets/tasks/edit_tasks_core.tsv \
  --runs 3 \
  --timeout 180 \
  --max-budget-usd 0.25

~/project/code-guide/assets/scripts/benchmark.sh \
  --tasks ~/project/code-guide/assets/tasks/benchmark_tasks_core.tsv \
  --runs 3 \
  --timeout 120 \
  --max-budget-usd 0.10
```

안정화 후 권장 반복:

```bash
~/project/code-guide/assets/scripts/benchmark_edit.sh --runs 5 --timeout 180 --max-budget-usd 0.25
~/project/code-guide/assets/scripts/benchmark.sh --runs 5 --timeout 120 --max-budget-usd 0.10
```

LLM 실행은 흔들리므로 1회 결과는 판단 근거가 아니라 스모크 테스트로만 봅니다. 정식 판단은 median 기준으로 합니다.

## 수동 리뷰 라벨

자동 metrics만으로 코드 품질을 판단할 수 없습니다. edit benchmark 결과는 사람이 diff를 보고 라벨링합니다.

권장 라벨:

```text
task_id
mode
run_id
diff_quality: better | same | worse
scope_quality: correct | too_broad | incomplete
test_quality: sufficient | weak | missing
notes
```

수동 리뷰에서 `worse`, `too_broad`, `incomplete`가 늘면 비용이 줄어도 실패입니다.

라벨 파일:

```text
assets/tasks/review_labels.tsv
```

## Release Gate

회사 공용 skill 후보로 올리려면 최소 아래 조건을 만족해야 합니다.

- 태스크 15개 이상
- 각 태스크 runs 3 이상
- skill의 test pass rate가 before보다 낮지 않을 것
- 수동 diff quality에서 `worse` 비율이 증가하지 않을 것
- `ambiguous_exploration_violation`이 before보다 낮을 것
- `read_only_violation`이 before보다 낮거나 0일 것
- `bash_shift_risk`가 before보다 낮을 것
- median output tokens, median cost, median tools 중 최소 2개가 개선될 것
- 명확한 edit task에서 작업 회피율이 증가하지 않을 것

## 개선 루프

반복 방식은 고정합니다.

```text
task corpus 작성
→ before/skill benchmark 실행
→ Quality Gate 먼저 확인
→ Efficiency Gate 확인
→ 실패 패턴 분류
→ SKILL.md 수정
→ 같은 태스크로 재실행
→ median과 수동 리뷰 비교
```

## 현재 최우선 개선 항목

1. smoke benchmark를 runs 1로 실행해 새 태스크/리포터가 깨지지 않는지 확인
2. core benchmark를 runs 3으로 실행해 median 기준 후보성을 판단
3. 실패 패턴을 `SKILL.md`에 반영
4. results를 run 단위 폴더로 저장하도록 개선
5. 태스크 코퍼스를 15~20개까지 확대

## 포지셔닝

`vibe_practice`가 코드 품질 원칙을 담당한다면, `code-guide`는 그 품질 기준을 해치지 않으면서 Claude Code의 사용량과 도구 호출을 통제하는 실행 규율입니다.

따라서 외부 설명은 다음처럼 합니다.

> 코드 품질 원칙을 baseline으로 유지하면서, Claude Code의 불필요한 탐색·도구 호출·출력 토큰을 줄이는 실무용 skill을 만들고 있습니다.
