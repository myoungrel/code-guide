#!/bin/bash
# Run one before/skill edit benchmark pair with low defaults.
#
# Usage:
#   ./benchmark_edit_cheap.sh
#   ./benchmark_edit_cheap.sh --task-id token_return
#   ./benchmark_edit_cheap.sh --tasks ../tasks/edit_tasks_core.tsv --task-id token_return

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ASSETS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TASKS_FILE="$ASSETS_DIR/tasks/edit_tasks_smoke.tsv"
TASK_ID=""
TIMEOUT_SECONDS="${CODE_GUIDE_TIMEOUT_SECONDS:-90}"
MAX_BUDGET_USD="${CODE_GUIDE_MAX_BUDGET_USD:-0.05}"
PERMISSION_MODE="${CODE_GUIDE_PERMISSION_MODE:-acceptEdits}"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --tasks) TASKS_FILE="$2"; shift 2 ;;
        --task-id) TASK_ID="$2"; shift 2 ;;
        --timeout) TIMEOUT_SECONDS="$2"; shift 2 ;;
        --max-budget-usd) MAX_BUDGET_USD="$2"; shift 2 ;;
        --permission-mode) PERMISSION_MODE="$2"; shift 2 ;;
        *) echo "Unknown argument: $1"; exit 1 ;;
    esac
done

if [ ! -f "$TASKS_FILE" ]; then
    echo "Tasks file not found: $TASKS_FILE"
    exit 1
fi

selected_line=""
while IFS= read -r line; do
    case "$line" in
        id$'\t'*) continue ;;
        "") continue ;;
    esac

    line_task_id="${line%%$'\t'*}"
    if [ -z "$TASK_ID" ] || [ "$line_task_id" = "$TASK_ID" ]; then
        selected_line="$line"
        break
    fi
done < "$TASKS_FILE"

if [ -z "$selected_line" ]; then
    echo "Task not found: ${TASK_ID:-<first task>}"
    exit 1
fi

IFS=$'\t' read -r task_id expect test_command trigger prompt <<< "$selected_line"

echo "== cheap edit before: $task_id =="
"$SCRIPT_DIR/measure_edit.sh" \
    --task-id "$task_id" \
    --run-id cheap \
    --expect "$expect" \
    --label "${task_id}_edit_before_cheap" \
    --timeout "$TIMEOUT_SECONDS" \
    --permission-mode "$PERMISSION_MODE" \
    --max-budget-usd "$MAX_BUDGET_USD" \
    --test "$test_command" \
    "$prompt"

echo
echo "== cheap edit skill: $task_id =="
"$SCRIPT_DIR/measure_edit.sh" \
    --skill "$trigger" \
    --task-id "$task_id" \
    --run-id cheap \
    --expect "$expect" \
    --label "${task_id}_edit_skill_cheap" \
    --timeout "$TIMEOUT_SECONDS" \
    --permission-mode "$PERMISSION_MODE" \
    --max-budget-usd "$MAX_BUDGET_USD" \
    --test "$test_command" \
    "$prompt"

python3 "$SCRIPT_DIR/summarize.py" \
    "$ASSETS_DIR/results/metrics_${task_id}_edit_before_cheap.json" \
    "$ASSETS_DIR/results/metrics_${task_id}_edit_skill_cheap.json"
