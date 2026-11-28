#!/usr/bin/env bash
# Task 9 test: claude-md 组件 — 部署全局 ~/.claude/CLAUDE.md（SSOT=claude/CLAUDE.md，copy 模式）
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"; cd "$REPO"
fail=0
asrt(){ if [ "$2" = 0 ]; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi; }
has(){ [[ "$1" == *"$2"* ]]; }

# SSOT 源文件存在
asrt "claude/CLAUDE.md 存在" $([ -f claude/CLAUDE.md ]; echo $?)

# 组件语法
bash -n components/62-claude-md.sh; asrt "62-claude-md 语法" $?

# dry-run：退出 0 + 结果行 + 指向 ~/.claude/CLAUDE.md
out=$(DRY_RUN=1 bash components/62-claude-md.sh 2>&1); rc=$?
asrt "claude-md dry-run exit 0" $([ "$rc" = 0 ]; echo $?)
has "$out" "__RESULT__|claude-md|"; asrt "claude-md 结果行" $?
has "$out" ".claude/CLAUDE.md"; asrt "dry-run 指向 ~/.claude/CLAUDE.md" $?

# --list 列出该组件
out=$(bash init.sh --list 2>&1)
has "$out" "claude-md"; asrt "list 显示 claude-md" $?
exit "$fail"