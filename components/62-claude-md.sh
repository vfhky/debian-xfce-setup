#!/usr/bin/env bash
# component: claude-md — 部署全局 ~/.claude/CLAUDE.md（SSOT=仓库 claude/CLAUDE.md，copy 模式）
set -uo pipefail
ID=claude-md; TYPE=script; ORDER=62; DESC="全局 Claude 约定 ~/.claude/CLAUDE.md"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../lib" && pwd)/common.sh"
body(){
  local src="$REPO_ROOT/claude/CLAUDE.md"
  [ -f "$src" ] || { fail "缺少源文件：$src"; return 1; }
  as_user "mkdir -p '$REAL_HOME/.claude' && cp '$src' '$REAL_HOME/.claude/CLAUDE.md'"
}
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then component_main; fi