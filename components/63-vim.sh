#!/usr/bin/env bash
# component: vim — 部署用户级 ~/.vimrc（SSOT=仓库 vim/vimrc，copy 模式）
set -uo pipefail
ID=vim; TYPE=script; ORDER=63; DESC="用户级 vim 配置 ~/.vimrc"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../lib" && pwd)/common.sh"
body(){
  local src="$REPO_ROOT/vim/vimrc"
  [ -f "$src" ] || { fail "缺少源文件：$src"; return 1; }
  as_user "cp '$src' '$REAL_HOME/.vimrc'"
}
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then component_main; fi