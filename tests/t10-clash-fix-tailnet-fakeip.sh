#!/usr/bin/env bash
# Task 10 test: clash-fix-tailnet-fakeip.sh
#   1) 隐私红线：脚本内不得出现个人 tailnet 域名 / Tailscale IP；默认值为空或占位符
#   2) Merge.yaml 写入 redir-host 不产生重复 dns: 顶层键（幂等、含已有 dns 块/已有 enhanced-mode）
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"; cd "$REPO"
SCRIPT="scripts/clash-fix-tailnet-fakeip.sh"
fail=0
asrt(){ if [ "$2" = 0 ]; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi; }
has(){ [[ "$1" == *"$2"* ]]; }

# --- 1) 语法 ---
bash -n "$SCRIPT"; asrt "script syntax" $?

# --- 2) 隐私红线（公开仓库硬性）---
# 默认值须为空(${1:-})或占位符(<...>)，不得为具体值（真实值经参数/环境变量注入）
dom_default="$(grep -m1 -E '^[[:space:]]*VERIFY_DOMAIN=' "$SCRIPT")"
ip_default="$(grep -m1 -E '^[[:space:]]*VERIFY_EXPECT_IP=' "$SCRIPT")"
echo "$dom_default" | grep -Eq ':-}|:-[[:space:]]*<'; asrt "VERIFY_DOMAIN 默认空/占位 ($dom_default)" $?
echo "$ip_default" | grep -Eq ':-}|:-[[:space:]]*<'; asrt "VERIFY_EXPECT_IP 默认空/占位 ($ip_default)" $?

# --- 3) set_redir_host_in_merge 行为（隔离 source，不触发 main）---
top_dns_count(){ grep -c '^dns:' "$1" 2>/dev/null || true; }
run_fn(){ ( source "$SCRIPT" >/dev/null 2>&1; set_redir_host_in_merge "$1" ) ; }

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

# case A: 空文件 -> 追加 dns 块
f="$tmp/a.yaml"; : > "$f"; run_fn "$f"
asrt "A: 恰一个 dns:" "$( [ "$(top_dns_count "$f")" = 1 ]; echo $? )"
has "$(cat "$f")" "enhanced-mode: redir-host"; asrt "A: 写入 redir-host" $?

# case B: 已有 dns 块但无 enhanced-mode -> 块内插入，不产生第二个 dns:
f="$tmp/b.yaml"; printf 'dns:\n  enable_ipv6: true\n' > "$f"; run_fn "$f"
asrt "B: 仍恰一个 dns:" "$( [ "$(top_dns_count "$f")" = 1 ]; echo $? )"
has "$(cat "$f")" "enhanced-mode: redir-host"; asrt "B: 块内插入 redir-host" $?
has "$(cat "$f")" "enable_ipv6: true"; asrt "B: 保留原有键" $?

# case C: 已有 enhanced-mode: fake-ip -> 原地替换，不重复
f="$tmp/c.yaml"; printf 'dns:\n  enhanced-mode: fake-ip\n' > "$f"; run_fn "$f"
asrt "C: 恰一个 dns:" "$( [ "$(top_dns_count "$f")" = 1 ]; echo $? )"
asrt "C: 恰一个 enhanced-mode" "$( [ "$(grep -c 'enhanced-mode:' "$f")" = 1 ]; echo $? )"
has "$(cat "$f")" "enhanced-mode: redir-host"; asrt "C: 替换为 redir-host" $?
if has "$(cat "$f")" "fake-ip"; then echo "FAIL: C: 仍残留 fake-ip"; fail=1; else echo "ok: C: 无 fake-ip 残留"; fi

# case D: 幂等 -> 二次运行内容不变
f="$tmp/d.yaml"; printf 'dns:\n  enhanced-mode: redir-host\n' > "$f"; before="$(cat "$f")"; run_fn "$f"
asrt "D: 幂等（内容不变）" "$( [ "$before" = "$(cat "$f")" ]; echo $? )"

exit "$fail"