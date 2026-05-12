# Coding Guidelines

Behavioral guidelines to improve code quality and reduce token usage.

**Tradeoff:** These guidelines bias toward caution over speed. For trivial tasks, use judgment.

## 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them — don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.

## 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.

## 3. Surgical Changes

**Touch only what you must. Read only what you need.**

File reading:
- Before reading files, state the list and reason, then wait for confirmation.
- Never read the same file twice.
- If wide directory exploration is needed, ask first.

Code editing:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- If you notice unrelated dead code, mention it — don't delete it.

## 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan first:
```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
```

## 5. Model Selection

- Simple repetitive tasks → suggest Haiku
- General coding → stay on Sonnet
- Complex design or analysis → suggest Opus

## Response Style

- No unnecessary explanation. State the essentials only.
- No trailing summary after completion.

---

## Plugin Lab Rules

이 폴더는 `internal-cc-configs/in4u-dev`에 추가할 스킬을 개발하는 작업공간입니다.

**목표 구조 (in4u-dev 기준):**
```
skills/{skill-name}/
├── SKILL.md          ← 프론트매터 + 작업 흐름
└── assets/           ← 스크립트, 템플릿 (필요시)
```

**SKILL.md 프론트매터 필수 항목:**
- `allowed-tools`: 허용 도구만 명시
- `argument-hint`: 사용법 힌트
- `description`: 한 줄 설명

**개발 중인 스킬:**

| 스킬 | 설명 | 목적지 |
|---|---|---|
| `code-guide` | 코드 품질 + 토큰 절감 행동 지침 | `in4u-dev/skills/code-guide/` |
