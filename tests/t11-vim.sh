#!/usr/bin/env bash
# Task 11 test: vim 组件 — 部署用户级 ~/.vimrc（SSOT=仓库 vimrc，copy 模式）
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"; cd "$REPO"
fail=0
asrt(){ if [ "$2" = 0 ]; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi; }
has(){ [[ "$1" == *"$2"* ]]; }

# SSOT 源文件存在，且禁用鼠标（拖选不进 Visual）
asrt "vim/vimrc 存在" $([ -f vim/vimrc ]; echo $?)
grep -q '^set mouse=$' vim/vimrc; asrt "vimrc 禁用 vim 鼠标" $?
grep -q '^colo solarized' vim/vimrc; asrt "vimrc 使用 solarized" $?
asrt "vim/colors/solarized.vim 存在" $([ -f vim/colors/solarized.vim ]; echo $?)

# 组件语法
bash -n components/63-vim.sh; asrt "63-vim 语法" $?

# dry-run：退出 0 + 结果行 + 指向 ~/.vimrc
out=$(DRY_RUN=1 bash components/63-vim.sh 2>&1); rc=$?
asrt "vim dry-run exit 0" $([ "$rc" = 0 ]; echo $?)
has "$out" "__RESULT__|vim|"; asrt "vim 结果行" $?
has "$out" ".vimrc"; asrt "dry-run 指向 ~/.vimrc" $?
has "$out" ".vim/colors"; asrt "dry-run 部署 colors 目录" $?

# --list 列出该组件
out=$(bash init.sh --list 2>&1)
has "$out" "vim"; asrt "list 显示 vim" $?
exit "$fail"