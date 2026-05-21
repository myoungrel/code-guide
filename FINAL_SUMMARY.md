# 최종 수정 내역 요약 (Final Summary)

이 문서는 에이전트(Claude Code)의 코드 품질을 높이면서 토큰 낭비를 줄이기 위해 진행했던 **"마이크로 스킬 실험"**부터 **"최종 원본 최적화"**까지의 모든 여정을 나중에 다시 볼 수 있도록 기록한 문서입니다.

---

## 1. 1차 시도: 마이크로 스킬(Micro-Skill) 아키텍처 실험
단일 거대 스킬이 단순 작업 시 토큰 오버헤드를 발생시키는 문제를 해결하기 위해, 스킬을 상황별로 분리하고 트리거하는 방식을 구축했습니다. (`code-guide` 프로젝트 내 반영)

* **스킬 분할 생성**:
  * `skills/clarify-broad-request/SKILL.md`: 애매한 질문 시 탐색하지 않고 역질문 유도
  * `skills/read-only-guard/SKILL.md`: 리뷰 작업 시 코드 수정 차단
  * `skills/vibe-practice-edit/SKILL.md`: 코드 수정 시에만 Karpathy 룰 적용
  * `skills/anti-spiral-guard/SKILL.md`: 무한 루프 폭주, 전체 재작성, 할루시네이션 방어용 억제기
* **벤치마크 파이프라인 개편**:
  * `assets/tasks/*_core.tsv` 파일들에 `trigger` 컬럼 신설
  * `benchmark.sh`, `measure.sh` 등의 스크립트가 `trigger` 값을 읽어 동적으로 `--skill`을 주입하도록 파이프라인 자동화

---

## 2. 방향 전환: 제약(방어)의 한계와 실용성
위와 같은 억제기(제약) 중심의 스킬들은 토큰을 절약하는 데는 성공했지만, 치명적인 단점이 발견되었습니다.
- 에러를 2번 시도 후 멈추게 하면, 사용자가 일일이 개입해야 하는 **수동적인 바보 AI**가 됨.
- Karpathy의 원본 철학인 **"Goal-Driven Execution(성공 기준을 던져주고 자율적으로 루프를 돌게 하라)"**의 본질과 정면으로 배치됨.

이에 따라 복잡한 마이크로 스킬 아키텍처나 메뉴 래퍼(Wrapper) 스크립트 제작을 중단하고, **가장 실용적인 단 하나의 해결책**으로 노선을 변경했습니다.

---

## 3. 최종 결론: `vibe_practice` 원본 최적화 적용
가장 훌륭한 퀄리티를 내는 `vibe_practice` 원본을 100% 살리면서, 가장 문제가 되었던 **"출력 토큰 낭비(수다쟁이 습성)"**만 핀셋으로 제거하는 규칙을 원본 맨 끝에 추가했습니다.

### 📍 최종 수정된 파일
- `/home/mljo/project/vibe_practice/CLAUDE.md`

### ✨ 추가된 핵심 내용 (Token Efficiency)
원본 파일 맨 마지막 66번 라인 아래에 다음 제약 조건을 추가했습니다.
```markdown
## 5. Token Efficiency (출력 토큰 최적화)

**Do not echo code back to the user. Keep thoughts concise.**

To prevent massive output token bloat while following the rigorous guidelines above:
- **No Code Echoing in Chat:** When you modify a file, do NOT print the full diff or the updated code block in your conversational response. You are editing files directly via tools, so there is zero need to show the user the code again. Just say "Updated `filename.py`".
- **Concise Reasoning:** When stating assumptions or plans (Think Before Coding), use exactly 2-3 extremely short bullet points. Do not write essays.
- **Silent Verification:** When you run tests (Goal-Driven Execution), do not print the entire console output of the test. Just state whether it passed or failed.
```

### 🎯 최종 기대 효과
이 단 한 번의 수정으로 인해 앞으로 `vibe_practice`를 사용할 때 다음과 같은 효과를 얻게 됩니다.
1. 계획은 짧게 세우고 (입력/출력 토큰 절약)
2. 수정한 전체 코드를 화면에 자랑하듯 뿌리지 않고 (출력 토큰 대폭 절약)
3. 테스트 콘솔 결과도 조용히 요약만 하므로 (어텐션 분산 방지)
👉 **Karpathy 룰의 퀄리티와 자율성을 100% 누리면서 낭비되는 토큰 요금만 완벽히 잘라냅니다.**
