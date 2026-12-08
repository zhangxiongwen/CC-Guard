#!/usr/bin/env python3
# 从 Claude Code 用户配置里去掉本公司出口检查。
# 全局 Hook 会在每次发消息前运行，Cursor 里的对话也会被拦住。只保留菜单栏程序监视 claude 进程。
import json
import os

path = os.path.expanduser("~/.claude/settings.json")
os.makedirs(os.path.dirname(path), exist_ok=True)
data = {}
if os.path.exists(path) and os.path.getsize(path) > 0:
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)

hooks = data.setdefault("hooks", {})
marker = "check-allowed-ip.sh"


def without_ours(items):
    kept = []
    for item in items or []:
        commands = [hook.get("command") or "" for hook in item.get("hooks") or []]
        if any(marker in cmd for cmd in commands):
            continue
        kept.append(item)
    return kept


for key in ("SessionStart", "UserPromptSubmit"):
    cleaned = without_ours(hooks.get(key))
    if cleaned:
        hooks[key] = cleaned
    else:
        hooks.pop(key, None)
if not hooks:
    data.pop("hooks", None)

with open(path, "w", encoding="utf-8") as handle:
    json.dump(data, handle, indent=2, ensure_ascii=False)
    handle.write("\n")
