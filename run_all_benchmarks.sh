#!/bin/bash
# Automatically run all core benchmarks (behavior and edit) and save the final summary.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ASSETS_DIR="$(cd "$SCRIPT_DIR/assets" && pwd)"
RESULTS_DIR="$ASSETS_DIR/results"

mkdir -p "$RESULTS_DIR"
rm -f "$RESULTS_DIR"/metrics_*.json
rm -f "$RESULTS_DIR"/final_summary.txt

echo "==========================================" > "$RESULTS_DIR/final_summary.txt"
echo " 🚀 Auto Benchmark Started at $(date)" >> "$RESULTS_DIR/final_summary.txt"
echo "==========================================" >> "$RESULTS_DIR/final_summary.txt"

echo "Running Behavior Benchmarks (runs=3)..."
./assets/scripts/benchmark.sh --tasks ./assets/tasks/benchmark_tasks_core.tsv --runs 3
echo "" >> "$RESULTS_DIR/final_summary.txt"
echo "--- Behavior Benchmark Summary ---" >> "$RESULTS_DIR/final_summary.txt"
python3 ./assets/scripts/summarize.py "$RESULTS_DIR"/metrics_*_before_*.json "$RESULTS_DIR"/metrics_*_skill_*.json >> "$RESULTS_DIR/final_summary.txt"

echo "Running Edit Benchmarks (runs=3)..."
./assets/scripts/benchmark_edit.sh --tasks ./assets/tasks/edit_tasks_core.tsv --runs 3
echo "" >> "$RESULTS_DIR/final_summary.txt"
echo "--- Full Edit Benchmark Summary ---" >> "$RESULTS_DIR/final_summary.txt"
python3 ./assets/scripts/summarize.py "$RESULTS_DIR"/metrics_*_before_*.json "$RESULTS_DIR"/metrics_*_skill_*.json >> "$RESULTS_DIR/final_summary.txt"

echo "==========================================" >> "$RESULTS_DIR/final_summary.txt"
echo " ✅ Auto Benchmark Completed at $(date)" >> "$RESULTS_DIR/final_summary.txt"
echo "==========================================" >> "$RESULTS_DIR/final_summary.txt"

echo "All benchmarks finished successfully!"
