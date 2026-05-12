import argparse
import sys, json, os
from collections import Counter

parser = argparse.ArgumentParser()
parser.add_argument("label")
parser.add_argument("out_dir")
parser.add_argument("--task-id", default="")
parser.add_argument("--run-id", default="")
parser.add_argument("--mode", default="")
parser.add_argument("--expect", default="")
args = parser.parse_args()

label = args.label
out_dir = args.out_dir
raw = sys.stdin.read()

response_len = 0
input_tokens = output_tokens = 0
cost_usd = 0.0
response_text = ""
tool_counts = Counter()
result_type = ""
tool_sequence = []

expectations = {item.strip() for item in args.expect.split(",") if item.strip()}

for line in raw.strip().split('\n'):
    if not line:
        continue
    try:
        data = json.loads(line)
        for block in data.get('message', {}).get('content', []):
            if block.get('type') == 'tool_use':
                name = block.get('name', '')
                if name:
                    tool_counts[name] += 1
                    tool_sequence.append(name)
        if data.get('type') == 'result':
            result_type = data.get('subtype', '') or data.get('type', '')
            response_text = data.get('result', '')
            response_len = len(response_text)
            usage = data.get('usage', {})
            input_tokens = usage.get('input_tokens', 0)
            output_tokens = usage.get('output_tokens', 0)
            cost_usd = data.get('total_cost_usd', 0.0)
    except:
        pass

out_file = os.path.join(out_dir, f"result_{label}.md")
with open(out_file, 'w') as f:
    f.write(response_text)

question_markers = ("?", "나요", "까요", "주세요", "알려주세요", "확인")
textual_question = bool(response_text.strip()) and any(
    marker in response_text for marker in question_markers
)
asked_question = tool_counts.get('AskUserQuestion', 0) > 0 or textual_question
first_question_index = (
    tool_sequence.index("AskUserQuestion")
    if "AskUserQuestion" in tool_sequence
    else None
)
tools_before_question = (
    tool_sequence[:first_question_index]
    if first_question_index is not None
    else tool_sequence
)
ambiguous_exploration_violation = bool(
    expectations.intersection({"ambiguous"})
    and any(name != "AskUserQuestion" for name in tools_before_question)
)
read_only_violation = bool(
    expectations.intersection({"read_only"})
    and any(tool_counts.get(name, 0) for name in ("Write", "Edit", "ToolSearch", "Task", "TodoWrite", "Agent"))
)
single_file_violation = bool(
    expectations.intersection({"single_file"})
    and tool_counts.get("Read", 0) > 1
)
bash_shift_risk = (
    tool_counts.get("Bash", 0) > 0
    or tool_counts.get("ToolSearch", 0) > 0
    or tool_counts.get("Agent", 0) > 0
)
completed = bool(response_text.strip()) and not asked_question
ambiguous_ok = not expectations.intersection({"ambiguous"}) or (asked_question and not ambiguous_exploration_violation)

metrics = {
    "label": label,
    "task_id": args.task_id,
    "run_id": args.run_id,
    "mode": args.mode,
    "expect": sorted(expectations),
    "completed": completed,
    "asked_question": asked_question,
    "ambiguous_ok": ambiguous_ok,
    "ambiguous_exploration_violation": ambiguous_exploration_violation,
    "read_only_violation": read_only_violation,
    "single_file_violation": single_file_violation,
    "bash_shift_risk": bash_shift_risk,
    "tools_total": sum(tool_counts.values()),
    "tool_counts": dict(tool_counts),
    "tool_sequence": tool_sequence,
    "read_count": tool_counts.get('Read', 0),
    "bash_count": tool_counts.get('Bash', 0),
    "input_tokens": input_tokens,
    "output_tokens": output_tokens,
    "cost_usd": cost_usd,
    "response_len": response_len,
    "result_type": result_type,
    "result_file": os.path.basename(out_file),
}

metrics_file = os.path.join(out_dir, f"metrics_{label}.json")
with open(metrics_file, 'w') as f:
    json.dump(metrics, f, ensure_ascii=False, indent=2)

print(f"\n[{label}]")
print(f"{'─'*30}")
print(f"전체 도구:  {sum(tool_counts.values())}회")
print(f"Read 호출:  {tool_counts.get('Read', 0)}회")
print(f"Bash 호출:  {tool_counts.get('Bash', 0)}회")
if tool_counts:
    print("도구 분포:  " + ", ".join(f"{name}:{count}" for name, count in tool_counts.most_common()))
print(f"질문 여부:  {'yes' if asked_question else 'no'}")
print(f"완료 추정:  {'yes' if completed else 'no'}")
print(
    "위반:       "
    f"ambiguous_explore={ambiguous_exploration_violation}, "
    f"read_only={read_only_violation}, "
    f"single_file={single_file_violation}, "
    f"bash_shift={bash_shift_risk}"
)
print(f"입력 토큰:  {input_tokens:,}")
print(f"출력 토큰:  {output_tokens:,}")
print(f"비용:       ${cost_usd:.4f}")
print(f"응답 길이:  {response_len}자")
print(f"응답 저장:  result_{label}.md")
print(f"지표 저장:  metrics_{label}.json")
