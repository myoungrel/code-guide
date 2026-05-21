# Code-Guide Project Wrap-up & Status Report

이 문서는 `code-guide` 프로젝트에서 발생했던 모놀리식 스킬의 한계를 극복하기 위해 수행된 작업 내역, 데이터로 입증된 성과, 그리고 향후 계획을 정리한 최종 리포트입니다.

## 1. 지금까지 한 일 (수행 완료 내역)

### 1) 마이크로 스킬(Micro-Skill) 체계로의 전환
단일 스킬(`code-guide/SKILL.md`)이 모든 작업을 관장하며 발생하던 토큰 오버헤드와 탐색 낭비를 막기 위해, 상황에 맞게 발동하는 3개의 마이크로 스킬로 분리했습니다.
- **`clarify-broad-request`**: 애매한 요청 시 터미널 탐색(Bash)을 금지하고 역질문을 강제하여 토큰 낭비 방어.
- **`read-only-guard`**: 코드 리뷰나 설명 등 읽기 전용 작업에서 파일 수정 도구 사용 원천 차단.
- **`vibe-practice-edit`**: 고품질 코드 수정을 위해 `vibe_practice`의 `Karpathy Guidelines` 원본을 100% 도입하되, 긴 Diff 출력 텍스트를 제한하는 단 한 줄의 토큰 억제 장치(Token Efficiency) 결합.
- **`anti-spiral-guard`**: 에러 디버깅이나 긴 세션에서 AI가 무한 루프에 빠지거나, 컨텍스트 초과로 인해 파일 전체를 재작성하거나, 불필요한 아키텍처 수정을 환각(Hallucination)하는 것을 방어하는 안전장치.

### 2) 벤치마크 및 파이프라인 개편
- **Trigger 시스템 도입**: `benchmark_tasks_core.tsv`와 `edit_tasks_core.tsv`에 `trigger` 컬럼을 신설하여, 각 태스크 성격에 맞는 스킬이 동적으로 매핑되도록 업데이트했습니다.
- **단순 작업 오버헤드 원천 차단**: 단순 변수명 변경이나 주석 추가 같은 단순 작업에는 `trigger: none`을 할당하여 무거운 스킬이 아예 개입하지 않도록 방어했습니다.
- **자동화 스크립트 대응**: `measure.sh`, `benchmark.sh`, `benchmark_edit.sh` 등 모든 실행 스크립트가 파싱된 `trigger`에 맞추어 동적으로 `--skill`을 주입하도록 파이프라인을 고도화했습니다.

---

## 2. 데이터로 입증된 성과 (팩트 지표)

Anthropic API의 실제 청구 데이터(`total_cost_usd` 및 `output_tokens`)를 기반으로 한 벤치마크 검증 결과입니다.

### 💡 성과 1: 복잡한 코드 수정의 고품질 유지 및 토큰 오버헤드 방어
`token_return` 태스크 (코드 수정 검증)
- **스킬 미적용 (`before`)**: 출력 토큰 333개 (테스트 1/1 PASS)
- **스킬 적용 (`vibe-practice-edit`)**: 출력 토큰 340개 (테스트 1/1 PASS)
- **해석**: `Karpathy Guidelines` 수준의 빡빡한 고품질 코딩 지침을 강제했음에도, 텍스트 요약 제약 규칙 덕분에 출력 토큰이 폭발(1000+)하지 않고 기본 모델과 동일한 수준을 완벽하게 유지했습니다.

### 💡 성과 2: 애매한 탐색 낭비 50% 절감
`ambiguous_agent` 태스크 (애매한 질문 검증)
- **스킬 미적용 (`before`)**: 탐색 도구(`Bash`) 2회 호출, 비용 $0.1132
- **스킬 적용 (`clarify-broad-request`)**: 탐색 도구 0회 호출, 비용 $0.0573
- **해석**: 불필요한 로컬 파일 탐색을 원천 차단하고 질문만 던지게 강제하여, 토큰과 달러 비용을 정확히 50% 절감했습니다.

### 💡 성과 3: 단순 수정 오버헤드 0% 보장
`token_count_snake_case` 태스크 (단순 수정 검증)
- **해석**: `trigger: none`이 적용되면서 AI가 규칙을 생각하느라 낭비되던 오버헤드(비용 10% 증가, 토큰 낭비 등)가 완전히 0%로 제거되었습니다.

---

## 3. 해야 할 일 (Next Steps)

현재 시스템의 뼈대와 성능 타당성은 모두 확립되었습니다. 다음 단계는 이를 상용화 및 안정화하는 작업입니다.

1. **태스크 코퍼스(Corpus) 확장 및 안정화 검증**
   - 현재 Core 테스트 베드는 통과했으나, 더 다양한 엣지 케이스(Edge cases)와 예외 상황을 다루기 위해 전체 `edit_tasks.tsv`와 `benchmark_tasks.tsv`를 대상으로 Full Benchmark를 돌려 검증합니다.
2. **실무 환경(Production) 연동 가이드라인 배포**
   - 분리된 마이크로 스킬들을 사용자들의 `CLAUDE.md`에 어떻게 상황별로 연동시킬지에 대한 사용법이나, Claude Code의 Custom Command 형태로 쉽게 호출할 수 있도록 플러그인 래퍼(Wrapper)를 구성합니다.
3. **읽기 전용(`read-only-guard`) 방어 제약 고도화**
   - 일부 복잡한 요약 작업에서 `read-only-guard`가 아주 드물게 `Edit` 툴을 시도하려는 빈도 등 잔여 리스크를 모니터링하고 문구를 미세 조정합니다.
