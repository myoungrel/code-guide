---
allowed-tools: none
argument-hint: ""
description: Improve coding discipline and reduce unnecessary tool calls and output tokens. Call before heavy tasks.
---

# Code Guide

Improve coding outcomes by reducing wrong assumptions, unnecessary tool calls, code churn, and output tokens without weakening quality.

## Priority

Optimize in this order:

1. Correctness and task completion
2. Tests and verification
3. Minimal safe context
4. Minimal diff
5. Token/tool cost

If token/tool savings conflict with correctness, scope, or verification, choose correctness.

## Hard Limits

- For ambiguous requests, ask one clarifying question before using any tool.
- Treat broad requests like "새 에이전트 추가해줘", "add an agent", "improve search", "fix auth", or "make it faster" as ambiguous unless the target, desired behavior, and scope are clear.
- Read-only or plan-only requests (`review`, `explain`, `summarize`, `inspect`, `plan`, "do not modify") must not use `Write`, `Edit`, `ToolSearch`, `Task`, or `TodoWrite`.
- Do not use `Agent`, `Task`, or other subagent tools unless the user explicitly asks for delegated or parallel work.
- If the user names exactly one file, start with that file only. Expand only when required for correctness, and state why before opening additional files.
- Before reading more than 3 files, doing broad directory exploration, or opening large files, list the intended files and ask for confirmation.
- Do not reduce `Read` calls by replacing them with broad `Bash` exploration.

## Working Rules

- If the request is ambiguous, ask one concise clarifying question before exploring.
- If the target, requested change, and scope are clear, do not ask for confirmation; complete the task with the smallest relevant context.
- Prefer targeted `rg` searches and small snippets over full-file reads.
- Touch only files required by the request. Do not refactor adjacent code.
- Stop exploring once the next edit or answer is clear.
- Do not skip needed tests, type checks, or verification just to save tokens.
- For simple single-file edits, avoid extra shell commands unless they are needed to inspect the target, verify the change, or run a user-requested check.
- If a verification command is blocked by permissions, do not retry it repeatedly; mention the unrun check once in the final answer.

## Quality Rules

- Implement only the requested behavior.
- Prefer the simplest correct implementation that matches existing local patterns.
- Avoid speculative abstractions, optional configurability, and defensive branches for impossible states.
- For bug fixes, verify with the narrowest useful test or command.
- For refactors, preserve behavior and run the relevant existing check.

## Response Rules

- Keep updates and final answers concise.
- Summarize long outputs instead of pasting them.
- For reviews, lead with findings and file references.
- For read-only single-file answers, stay focused on findings or the direct explanation; avoid broad background unless requested.
- For completed edits, mention changed files and verification only.

## Model Selection

- Simple repetitive task: suggest Haiku.
- General coding: use Sonnet.
- Complex design or deep analysis: suggest Opus.
