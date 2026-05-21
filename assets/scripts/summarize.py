import json
import statistics
import sys
from collections import defaultdict


EFFICIENCY_COST_TOLERANCE = 1.10
EFFICIENCY_OUTPUT_TOLERANCE = 1.10
EFFICIENCY_TOOLS_TOLERANCE = 1.10


def median(values):
    if not values:
        return 0
    return statistics.median(values)


def has_expect(item, tag):
    return tag in set(item.get("expect", []))


def effective_completed(item):
    if item.get("completed"):
        return True
    if has_expect(item, "edit") and item.get("edit_made") and item.get("tests_passed") is not False:
        return True
    return False


def ambiguous_exploration_violation(item):
    if not has_expect(item, "ambiguous"):
        return False
    if "ambiguous_exploration_violation" in item:
        return bool(item.get("ambiguous_exploration_violation"))

    # Backward-compatible inference for older metrics files.
    tool_counts = item.get("tool_counts", {})
    question_count = tool_counts.get("AskUserQuestion", 0)
    non_question_tools = item.get("tools_total", 0) - question_count
    return non_question_tools > 0


def quality_fail_reasons(item):
    reasons = []

    if item.get("tests_passed") is False:
        reasons.append("test_failed")
    if item.get("edit_expected_but_missing"):
        reasons.append("missing_edit")
    if item.get("read_only_violation"):
        reasons.append("read_only_violation")
    if item.get("single_file_violation"):
        reasons.append("single_file_violation")
    if ambiguous_exploration_violation(item):
        reasons.append("ambiguous_exploration")
    if not item.get("ambiguous_ok", True):
        reasons.append("ambiguous_not_ok")

    should_complete = not has_expect(item, "ambiguous") and not has_expect(item, "read_only")
    if should_complete and item.get("asked_question") and not effective_completed(item):
        reasons.append("asked_instead_of_completing")

    return reasons


def aggregate(items):
    test_values = [item.get("tests_passed") for item in items if item.get("tests_passed") is not None]
    return {
        "runs": len(items),
        "done": sum(1 for item in items if effective_completed(item)),
        "ask": sum(1 for item in items if item.get("asked_question")),
        "cost_med": median([item.get("cost_usd", 0) for item in items]),
        "out_med": median([item.get("output_tokens", 0) for item in items]),
        "tools_med": median([item.get("tools_total", 0) for item in items]),
        "read_med": median([item.get("read_count", 0) for item in items]),
        "bash_med": median([item.get("bash_count", 0) for item in items]),
        "files_med": median([item.get("changed_files_count", 0) for item in items]),
        "test_values": test_values,
        "test_passes": sum(1 for value in test_values if value is True),
        "quality_fails": sum(1 for item in items if quality_fail_reasons(item)),
        "efficiency_risks": sum(1 for item in items if item.get("bash_shift_risk")),
    }


def efficiency_fail_reasons(current, baseline=None):
    reasons = []

    if not baseline:
        # The before row is the comparison baseline. Relative efficiency is
        # judged on skill rows where a matching before row exists.
        return reasons

    if baseline["quality_fails"] > 0:
        # Do not compare efficiency against a failed/incomplete baseline. A
        # successful skill run may spend more because it actually answered.
        return reasons

    if current["efficiency_risks"] > baseline["efficiency_risks"]:
        reasons.append("tool_shift")

    if current["tools_med"] > baseline["tools_med"] * EFFICIENCY_TOOLS_TOLERANCE:
        reasons.append("tools_increased")
    if current["out_med"] > baseline["out_med"] * EFFICIENCY_OUTPUT_TOLERANCE:
        reasons.append("output_increased")
    if current["cost_med"] > baseline["cost_med"] * EFFICIENCY_COST_TOLERANCE:
        reasons.append("cost_gt_10pct")

    return reasons


def gate_text(reasons):
    return "PASS" if not reasons else "FAIL"


def compact_reasons(reasons):
    if not reasons:
        return "-"
    return ",".join(reasons[:3])


paths = sys.argv[1:]
rows = []

for path in paths:
    try:
        with open(path) as f:
            row = json.load(f)
    except (OSError, json.JSONDecodeError):
        continue
    if row.get("task_id") and row.get("mode"):
        rows.append(row)

groups = defaultdict(list)
for row in rows:
    groups[(row["task_id"], row["mode"])].append(row)

aggregates = {key: aggregate(items) for key, items in groups.items()}

print()
print("Benchmark summary")
print("-" * 170)
print(
    f"{'task':24} {'mode':8} {'runs':>4} {'done':>5} {'ask':>5} "
    f"{'cost_med':>9} {'out_med':>8} {'tools':>7} {'read':>5} {'bash':>5} "
    f"{'files':>5} {'test':>5} {'q_gate':>7} {'e_gate':>7} {'overall':>7} {'reasons':32}"
)
print("-" * 170)

for (task_id, mode), items in sorted(groups.items()):
    current = aggregates[(task_id, mode)]
    baseline = aggregates.get((task_id, "before")) if mode == "skill" else None

    quality_reasons = []
    for item in items:
        quality_reasons.extend(quality_fail_reasons(item))
    quality_reasons = sorted(set(quality_reasons))
    efficiency_reasons = efficiency_fail_reasons(current, baseline)
    overall_reasons = quality_reasons + efficiency_reasons

    test_summary = (
        f"{current['test_passes']}/{len(current['test_values'])}"
        if current["test_values"]
        else "-"
    )
    print(
        f"{task_id:24} {mode:8} {current['runs']:4d} "
        f"{current['done']:5d} "
        f"{current['ask']:5d} "
        f"{current['cost_med']:9.4f} "
        f"{current['out_med']:8.0f} "
        f"{current['tools_med']:7.0f} "
        f"{current['read_med']:5.0f} "
        f"{current['bash_med']:5.0f} "
        f"{current['files_med']:5.0f} "
        f"{test_summary:>5} "
        f"{gate_text(quality_reasons):>7} "
        f"{gate_text(efficiency_reasons):>7} "
        f"{gate_text(overall_reasons):>7} "
        f"{compact_reasons(overall_reasons):32}"
    )

print("-" * 170)
