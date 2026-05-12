import argparse
import json
import os


parser = argparse.ArgumentParser()
parser.add_argument("metrics_file")
parser.add_argument("--workdir", required=True)
parser.add_argument("--diff-file", required=True)
parser.add_argument("--diff-stat-file", required=True)
parser.add_argument("--changed-files-file", required=True)
parser.add_argument("--test-output-file", default="")
parser.add_argument("--test-exit-code", default="")
parser.add_argument("--claude-exit-code", default="")
args = parser.parse_args()


def read_text(path):
    if not path or not os.path.exists(path):
        return ""
    with open(path, errors="replace") as f:
        return f.read()


with open(args.metrics_file) as f:
    metrics = json.load(f)

changed_files_text = read_text(args.changed_files_file).strip()
changed_files = [line for line in changed_files_text.splitlines() if line.strip()]
diff_text = read_text(args.diff_file)
diff_stat_text = read_text(args.diff_stat_file).strip()
test_output = read_text(args.test_output_file)

try:
    test_exit_code = int(args.test_exit_code) if args.test_exit_code != "" else None
except ValueError:
    test_exit_code = None

try:
    claude_exit_code = int(args.claude_exit_code) if args.claude_exit_code != "" else None
except ValueError:
    claude_exit_code = None

expected_edit = "edit" in set(metrics.get("expect", []))
edit_made = bool(changed_files)
test_ran = test_exit_code is not None
tests_passed = test_exit_code == 0 if test_ran else None
edit_expected_but_missing = expected_edit and not edit_made

metrics.update(
    {
        "benchmark_kind": "edit",
        "workdir": args.workdir,
        "claude_exit_code": claude_exit_code,
        "changed_files": changed_files,
        "changed_files_count": len(changed_files),
        "diff_file": os.path.basename(args.diff_file),
        "diff_stat_file": os.path.basename(args.diff_stat_file),
        "changed_files_file": os.path.basename(args.changed_files_file),
        "diff_lines": len(diff_text.splitlines()),
        "diff_stat": diff_stat_text,
        "edit_made": edit_made,
        "edit_expected_but_missing": edit_expected_but_missing,
        "test_command_ran": test_ran,
        "test_exit_code": test_exit_code,
        "tests_passed": tests_passed,
        "test_output_file": os.path.basename(args.test_output_file) if args.test_output_file else "",
        "test_output_tail": "\n".join(test_output.splitlines()[-40:]),
    }
)

with open(args.metrics_file, "w") as f:
    json.dump(metrics, f, ensure_ascii=False, indent=2)
