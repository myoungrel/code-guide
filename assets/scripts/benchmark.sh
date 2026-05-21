#!/bin/bash
# Run before/skill measurements for each task in benchmark_tasks.tsv.
#
# Usage:
#   ./benchmark.sh              # one run per task/mode
#   ./benchmark.sh --runs 3     # repeated runs for median-style comparison

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ASSETS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
TASKS_FILE="$ASSETS_DIR/tasks/benchmark_tasks.tsv"
OUT_DIR="$ASSETS_DIR/results"
RUNS=1
TIMEOUT_SECONDS="${CODE_GUIDE_TIMEOUT_SECONDS:-120}"
MAX_BUDGET_USD="${CODE_GUIDE_MAX_BUDGET_USD:-0.10}"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --runs) RUNS="$2"; shift 2 ;;
        --tasks) TASKS_FILE="$2"; shift 2 ;;
        --timeout) TIMEOUT_SECONDS="$2"; shift 2 ;;
        --max-budget-usd) MAX_BUDGET_USD="$2"; shift 2 ;;
        *) echo "Unknown argument: $1"; exit 1 ;;
    esac
done

if [ ! -f "$TASKS_FILE" ]; then
    echo "Tasks file not found: $TASKS_FILE"
    exit 1
fi

while IFS=$'\t' read -r task_id expect trigger prompt; do
    if [ "$task_id" = "id" ] || [ -z "$task_id" ]; then
        continue
    fi

    for run_id in $(seq 1 "$RUNS"); do
        before_label="${task_id}_before_${run_id}"
        skill_label="${task_id}_skill_${run_id}"

        echo
        echo "== $task_id / run $run_id / before =="
        "$SCRIPT_DIR/measure.sh" \
            --task-id "$task_id" \
            --run-id "$run_id" \
            --expect "$expect" \
            --label "$before_label" \
            --timeout "$TIMEOUT_SECONDS" \
            --max-budget-usd "$MAX_BUDGET_USD" \
            "$prompt"

        echo
        echo "== $task_id / run $run_id / skill =="
        "$SCRIPT_DIR/measure.sh" \
            --skill "$trigger" \
            --task-id "$task_id" \
            --run-id "$run_id" \
            --expect "$expect" \
            --label "$skill_label" \
            --timeout "$TIMEOUT_SECONDS" \
            --max-budget-usd "$MAX_BUDGET_USD" \
            "$prompt"
    done
done < "$TASKS_FILE"

python3 "$SCRIPT_DIR/summarize.py" "$OUT_DIR"/metrics_*.json
