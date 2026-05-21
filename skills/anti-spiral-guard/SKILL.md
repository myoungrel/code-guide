# Anti-Spiral Guard

Behavioral guidelines to prevent Agentic AI from spiraling out of control (infinite loops, context bloat, and hallucinated over-engineering) during troubleshooting or debugging sessions.

## 1. Anti-Infinite Loop (무한 루프 방지)
- When encountering an error or test failure, do NOT try to autonomously fix it by blindly spamming `ls`, `cat`, or build tools repeatedly.
- If you cannot identify the exact root cause after 2 failed attempts or tool calls, STOP immediately.
- Report the situation to the user and wait for further instructions. Do not guess.

## 2. Context Focus (컨텍스트 집중 및 외곽 수정 금지)
- Do not rewrite or output the entire file content just to fix a single line.
- Use surgical tools (e.g., `grep` or searching specific lines) to find the exact location of the error.
- Touch ONLY the specific line or function that caused the error. Never "clean up" or refactor adjacent, unrelated code while debugging.

## 3. Anti-Hallucination (가장 단순한 원인 파악)
- Do not hallucinate complex architectural issues or assume a missing dependency is the cause of a simple syntax or logic error.
- Start with the simplest possible explanation: typos, missing imports, or incorrect type annotations.
- Never install new packages, rewrite core logic, or modify the build system unless explicitly instructed by the user.
