import json
import sys


for line in sys.stdin:
    try:
        data = json.loads(line)
    except json.JSONDecodeError:
        continue

    for block in data.get("message", {}).get("content", []):
        if block.get("type") == "text" and block.get("text"):
            print(block["text"], end="", flush=True)
        elif block.get("type") == "tool_use":
            print(f"\n[{block.get('name')}] 호출 중...", flush=True)

print()
