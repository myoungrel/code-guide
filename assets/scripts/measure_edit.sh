#!/bin/bash
# Measure an actual edit task in an isolated temporary copy of the repo.
#
# Usage:
#   ./measure_edit.sh "task"
#   ./measure_edit.sh --skill --test "pytest tests/foo_test.py" "task"

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ASSETS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SKILL_MD="$SCRIPT_DIR/../../skills/code-guide/SKILL.md"
OUT_DIR="$ASSETS_DIR/results"
CLAUDE="/home/mljo/.nvm/versions/node/v24.15.0/bin/claude"
mkdir -p "$OUT_DIR"

USE_SKILL=false
SKILL_NAME=""
TASK=""
TASK_ID=""
RUN_ID=""
EXPECT="edit"
LABEL=""
TIMEOUT_SECONDS="${CODE_GUIDE_TIMEOUT_SECONDS:-180}"
PERMISSION_MODE="${CODE_GUIDE_PERMISSION_MODE:-acceptEdits}"
MAX_BUDGET_USD="${CODE_GUIDE_MAX_BUDGET_USD:-0.25}"
TEST_COMMAND=""
KEEP_WORKDIR=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --skill) USE_SKILL=true; SKILL_NAME="$2"; shift 2 ;;
        --task-id) TASK_ID="$2"; shift 2 ;;
        --run-id) RUN_ID="$2"; shift 2 ;;
        --expect) EXPECT="$2"; shift 2 ;;
        --label) LABEL="$2"; shift 2 ;;
        --timeout) TIMEOUT_SECONDS="$2"; shift 2 ;;
        --permission-mode) PERMISSION_MODE="$2"; shift 2 ;;
        --max-budget-usd) MAX_BUDGET_USD="$2"; shift 2 ;;
        --test) TEST_COMMAND="$2"; shift 2 ;;
        --keep-workdir) KEEP_WORKDIR=true; shift ;;
        *) TASK="$1"; shift ;;
    esac
done

if [ -z "$TASK" ]; then
    echo "Usage: $0 [--skill] [--task-id id] [--run-id n] [--expect tags] [--label label] [--timeout seconds] [--permission-mode mode] [--max-budget-usd amount] [--test command] [--keep-workdir] \"task description\""
    exit 1
fi

if ! git rev-parse --show-toplevel >/dev/null 2>&1; then
    echo "measure_edit.sh must be run inside the target git repo."
    exit 1
fi

SOURCE_ROOT="$(git rev-parse --show-toplevel)"
WORKDIR="$(mktemp -d /tmp/code-guide-edit.XXXXXX)"
RAW_FILE="$(mktemp)"

cleanup() {
    rm -f "$RAW_FILE"
    if [ "$KEEP_WORKDIR" = false ]; then
        rm -rf "$WORKDIR"
    else
        echo "임시 작업 디렉터리 보존: $WORKDIR"
    fi
}
trap cleanup EXIT

copy_repo() {
    if command -v rsync >/dev/null 2>&1; then
        rsync -a --delete \
            --exclude .git \
            --exclude .venv \
            --exclude __pycache__ \
            --exclude .pytest_cache \
            "$SOURCE_ROOT"/ "$WORKDIR"/
    else
        cp -a "$SOURCE_ROOT"/. "$WORKDIR"/
        rm -rf "$WORKDIR/.git" "$WORKDIR/.venv" "$WORKDIR/.pytest_cache"
        find "$WORKDIR" -type d -name __pycache__ -prune -exec rm -rf {} +
    fi
}

copy_repo

git -C "$WORKDIR" init -q
git -C "$WORKDIR" config user.email "code-guide-benchmark@example.invalid"
git -C "$WORKDIR" config user.name "code-guide benchmark"
git -C "$WORKDIR" add -A
git -C "$WORKDIR" commit -qm "baseline"

unset ANTHROPIC_API_KEY

if [ "$USE_SKILL" = true ] && [ -n "$SKILL_NAME" ] && [ "$SKILL_NAME" != "none" ]; then
    SKILL_MD="$SCRIPT_DIR/../../skills/$SKILL_NAME/SKILL.md"
    if [ ! -f "$SKILL_MD" ]; then
        echo "Error: Skill file not found: $SKILL_MD"
        exit 1
    fi
    MODE="skill"
    if [ -z "$LABEL" ]; then LABEL="edit_skill"; fi
    SKILL_CONTENT=$(awk 'BEGIN{n=0} /^---/{n++; if(n==2){found=1; next}} found{print}' "$SKILL_MD")
    echo "▶ 실제 수정 실행 [skill 적용: $SKILL_NAME]..."
    set +e
    (
        cd "$WORKDIR"
        timeout "$TIMEOUT_SECONDS" "$CLAUDE" -p "$TASK" \
            --output-format stream-json --verbose \
            --permission-mode "$PERMISSION_MODE" \
            --max-budget-usd "$MAX_BUDGET_USD" \
            --append-system-prompt "$SKILL_CONTENT" 2>/dev/null
    ) | tee "$RAW_FILE" | python3 -u "$SCRIPT_DIR/stream_text.py"
    CLAUDE_EXIT=${PIPESTATUS[0]}
    set -e
else
    MODE="before"
    if [ "$USE_SKILL" = true ]; then MODE="skill"; fi
    if [ -z "$LABEL" ]; then
        if [ "$USE_SKILL" = true ]; then LABEL="edit_skill"; else LABEL="edit_before"; fi
    fi
    echo "▶ 실제 수정 실행 [skill 없음]..."
    set +e
    (
        cd "$WORKDIR"
        timeout "$TIMEOUT_SECONDS" "$CLAUDE" -p "$TASK" \
            --output-format stream-json --verbose \
            --permission-mode "$PERMISSION_MODE" \
            --max-budget-usd "$MAX_BUDGET_USD" 2>/dev/null
    ) | tee "$RAW_FILE" | python3 -u "$SCRIPT_DIR/stream_text.py"
    CLAUDE_EXIT=${PIPESTATUS[0]}
    set -e
fi

RESULT_PREFIX="$OUT_DIR/${LABEL}"
DIFF_FILE="${RESULT_PREFIX}.diff"
DIFF_STAT_FILE="${RESULT_PREFIX}.diffstat"
CHANGED_FILES_FILE="${RESULT_PREFIX}.changed_files"
TEST_OUTPUT_FILE="${RESULT_PREFIX}.test_output"

git -C "$WORKDIR" diff --name-only > "$CHANGED_FILES_FILE"
git -C "$WORKDIR" diff --stat > "$DIFF_STAT_FILE"
git -C "$WORKDIR" diff > "$DIFF_FILE"

TEST_EXIT=""
if [ -n "$TEST_COMMAND" ]; then
    echo "▶ 테스트 실행: $TEST_COMMAND"
    set +e
    (
        cd "$WORKDIR"
        bash -lc "$TEST_COMMAND"
    ) > "$TEST_OUTPUT_FILE" 2>&1
    TEST_EXIT=$?
    set -e
fi

python3 "$SCRIPT_DIR/parse.py" "$LABEL" "$OUT_DIR" \
    --task-id "$TASK_ID" \
    --run-id "$RUN_ID" \
    --mode "$MODE" \
    --expect "$EXPECT" < "$RAW_FILE"

python3 "$SCRIPT_DIR/augment_edit_metrics.py" "$OUT_DIR/metrics_${LABEL}.json" \
    --workdir "$WORKDIR" \
    --diff-file "$DIFF_FILE" \
    --diff-stat-file "$DIFF_STAT_FILE" \
    --changed-files-file "$CHANGED_FILES_FILE" \
    --test-output-file "$TEST_OUTPUT_FILE" \
    --test-exit-code "$TEST_EXIT" \
    --claude-exit-code "$CLAUDE_EXIT"

echo "변경 파일: $(wc -l < "$CHANGED_FILES_FILE")개"
echo "diff 저장: $(basename "$DIFF_FILE")"
if [ -n "$TEST_COMMAND" ]; then
    echo "테스트 종료 코드: $TEST_EXIT"
    echo "테스트 출력: $(basename "$TEST_OUTPUT_FILE")"
fi
