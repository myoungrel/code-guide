#!/bin/bash
# Usage:
#   ./measure.sh "task"          # without skill
#   ./measure.sh --skill "task"  # with code-guide skill

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ASSETS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SKILL_MD="$SCRIPT_DIR/../../skills/code-guide/SKILL.md"
OUT_DIR="$ASSETS_DIR/results"
CLAUDE="/home/mljo/.nvm/versions/node/v24.15.0/bin/claude"
TMPFILE=$(mktemp)
trap 'rm -f "$TMPFILE"' EXIT
mkdir -p "$OUT_DIR"

USE_SKILL=false
SKILL_NAME=""
TASK=""
TASK_ID=""
RUN_ID=""
EXPECT=""
LABEL=""
TIMEOUT_SECONDS="${CODE_GUIDE_TIMEOUT_SECONDS:-120}"
MAX_BUDGET_USD="${CODE_GUIDE_MAX_BUDGET_USD:-0.10}"

while [[ $# -gt 0 ]]; do
    case $1 in
        --skill) USE_SKILL=true; SKILL_NAME="$2"; shift 2 ;;
        --task-id) TASK_ID="$2"; shift 2 ;;
        --run-id) RUN_ID="$2"; shift 2 ;;
        --expect) EXPECT="$2"; shift 2 ;;
        --label) LABEL="$2"; shift 2 ;;
        --timeout) TIMEOUT_SECONDS="$2"; shift 2 ;;
        --max-budget-usd) MAX_BUDGET_USD="$2"; shift 2 ;;
        *) TASK="$1"; shift ;;
    esac
done

if [ -z "$TASK" ]; then
    echo "Usage: $0 [--skill] [--task-id id] [--run-id n] [--expect tags] [--label label] [--timeout seconds] [--max-budget-usd amount] \"task description\""
    exit 1
fi

unset ANTHROPIC_API_KEY

if [ "$USE_SKILL" = true ] && [ -n "$SKILL_NAME" ] && [ "$SKILL_NAME" != "none" ]; then
    SKILL_MD="$SCRIPT_DIR/../../skills/$SKILL_NAME/SKILL.md"
    if [ ! -f "$SKILL_MD" ]; then
        echo "Error: Skill file not found: $SKILL_MD"
        exit 1
    fi
    SKILL_CONTENT=$(awk 'BEGIN{n=0} /^---/{n++; if(n==2){found=1; next}} found{print}' "$SKILL_MD")
    MODE="skill"
    if [ -z "$LABEL" ]; then LABEL="skill"; fi
    echo "▶ 실행 중 [skill 적용: $SKILL_NAME]..."
    timeout "$TIMEOUT_SECONDS" "$CLAUDE" -p "$TASK" \
        --output-format stream-json --verbose \
        --permission-mode plan \
        --max-budget-usd "$MAX_BUDGET_USD" \
        --append-system-prompt "$SKILL_CONTENT" 2>/dev/null \
    | tee "$TMPFILE" \
    | python3 -u "$SCRIPT_DIR/stream_text.py"
else
    MODE="before"
    if [ "$USE_SKILL" = true ]; then MODE="skill"; fi
    if [ -z "$LABEL" ]; then LABEL="$MODE"; fi
    echo "▶ 실행 중 [skill 없음]..."
    timeout "$TIMEOUT_SECONDS" "$CLAUDE" -p "$TASK" \
        --output-format stream-json --verbose \
        --permission-mode plan \
        --max-budget-usd "$MAX_BUDGET_USD" 2>/dev/null \
    | tee "$TMPFILE" \
    | python3 -u "$SCRIPT_DIR/stream_text.py"
fi

python3 "$SCRIPT_DIR/parse.py" "$LABEL" "$OUT_DIR" \
    --task-id "$TASK_ID" \
    --run-id "$RUN_ID" \
    --mode "$MODE" \
    --expect "$EXPECT" < "$TMPFILE"
