#!/usr/bin/env bash
# clash-fix-tailnet-fakeip.sh
#
# 通用修复：Clash Verge(mihomo) 的 fake-ip DNS 会劫持「真实指向 tailnet 的域名」，
# 使其解析成假 IP（198.18.0.0/16 / 2001:2::/64），连接被送进代理出口（不在 tailnet）
# 而失败——典型症状：<tailnet-domain> 等内网服务 TLS eof / 超时。
#
# 方法：把 DNS enhanced-mode 从 fake-ip 改为 redir-host（对每个域名返回真实 IP）。
# 配合已有的 tun.route-exclude-address(100.64.0.0/10, fd7a:115c:a1e0::/48) 与
# IP-CIDR,100.64.0.0/10,DIRECT，任何解析进 tailnet 的域名都会自动直连 Tailscale，
# 无需逐域名维护 fake-ip-filter —— 这是通用解法。
#
# 特性：幂等、自动备份、经 mihomo API 热重载、可验证；不含任何密钥（sudo 交互输入密码）。
#
# 用法：
#   bash scripts/clash-fix-tailnet-fakeip.sh [验证域名] [期望真实IP]
#   两个参数留空则只改配置、跳过可达性验证；真实值经命令行/环境变量注入，不写进仓库。
set -euo pipefail

# set_redir_host_in_merge <file>
# 契约：确保文件含 enhanced-mode: redir-host，且绝不产生重复 dns: 顶层键；幂等。
#   - 无 dns: 块        -> 末尾追加 dns:\n  enhanced-mode: redir-host
#   - 有 dns: 块无该键  -> 在 dns: 行后插入 enhanced-mode（保留块内原有键）
#   - 已有 enhanced-mode -> 原地改写为 redir-host（不重复该键）
set_redir_host_in_merge() {
  local f="$1"
  # 已满足则幂等返回
  grep -qE '^[[:space:]]*enhanced-mode:[[:space:]]*redir-host' "$f" && return 0
  local tmp; tmp="$(mktemp)"
  awk '
    BEGIN { indns=0; done=0 }
    /^dns:[[:space:]]*$/ {                         # 顶层 dns: 行
      print; indns=1
      if (!done) { print "  enhanced-mode: redir-host"; done=1 }
      next
    }
    indns && /^[[:space:]]+enhanced-mode:/ {        # dns 块内 enhanced-mode：改写一次
      if (!done) { print "  enhanced-mode: redir-host"; done=1 }
      next
    }
    indns && /^[^[:space:]]/ { indns=0 }            # 离开 dns 块（遇到新的顶层键）
    { print }
  ' "$f" > "$tmp"
  # 整份文件都没有 dns: 块才追加（避免重复顶层键）
  grep -q '^dns:' "$tmp" || printf '\ndns:\n  enhanced-mode: redir-host\n' >> "$tmp"
  cat "$tmp" > "$f"                                # 写回原 inode，保留属主/权限
  rm -f "$tmp"
}

main() {
  VERIFY_DOMAIN="${1:-}"
  VERIFY_EXPECT_IP="${2:-}"

  # 1) 定位 Clash Verge Rev 用户配置目录（可用 CLASH_VERGE_DIR 覆盖）
  CV_DIR="${CLASH_VERGE_DIR:-$HOME/.local/share/io.github.clash-verge-rev.clash-verge-rev}"
  MERGE="$CV_DIR/profiles/Merge.yaml"
  [ -d "$CV_DIR" ] || { echo "找不到 Clash Verge 配置目录: $CV_DIR" >&2; exit 1; }

  # 2) 定位运行态配置与 mihomo 进程
  RUNTIME="${CLASH_RUNTIME_CONFIG:-/var/lib/clash-verge-service/users/1000/runtime/config.yaml}"
  MIHOMO_PID="$(pgrep -f verge-mihomo | head -1 || true)"
  [ -n "$MIHOMO_PID" ] || { echo "未找到运行中的 verge-mihomo 进程" >&2; exit 1; }

  # 3) 备份（运行态为 root 属主，需 sudo）
  ts="$(date +%Y%m%d_%H%M%S)"
  cp "$MERGE" "$MERGE.bak-$ts"
  echo "已备份: $MERGE.bak-$ts"
  sudo cp "$RUNTIME" "$RUNTIME.bak-$ts"
  echo "已备份: $RUNTIME.bak-$ts"

  # 4) 持久化：全局 Merge 增加 redir-host（对所有订阅生效，幂等、不产生重复 dns:）
  set_redir_host_in_merge "$MERGE"
  echo "已确保 $MERGE 的 dns.enhanced-mode: redir-host"

  # 5) 立即生效：改运行态 enhanced-mode
  sudo sed -i 's/enhanced-mode:[[:space:]]*fake-ip/enhanced-mode: redir-host/' "$RUNTIME"
  echo "运行态 enhanced-mode -> $(sudo grep -m1 enhanced-mode "$RUNTIME")"

  # 6) 取 mihomo 实际监听的 ext-ctl socket（进程 cmdline 的 -ext-ctl-unix 值）
  LIVE_SOCK="$(tr '\0' '\n' <"/proc/$MIHOMO_PID/cmdline" | awk '/^-ext-ctl-unix$/{getline; print; exit}')"
  [ -n "${LIVE_SOCK:-}" ] || LIVE_SOCK="/run/clash-verge-service/users/1000/verge-mihomo.sock"
  echo "使用 socket: $LIVE_SOCK"

  # 7) 热重载（期望 204）
  code="$(sudo curl -s -o /dev/null -w '%{http_code}' -X PUT --unix-socket "$LIVE_SOCK" \
    'http://localhost/configs?force=true' -H 'Content-Type: application/json' \
    -d "{\"path\":\"$RUNTIME\"}")"
  echo "reload http=$code (期望 204)"
  [ "$code" = "204" ] || { echo "⚠️ 热重载失败 (http=$code)：配置已写入但未生效，请在 Clash Verge 重新激活一次订阅。" >&2; exit 2; }
  sleep 2

  # 8) 验证（仅当给了域名+期望 IP）：解析应为真实 IP、访问应 200
  [ -n "$VERIFY_DOMAIN" ] && [ -n "$VERIFY_EXPECT_IP" ] || { echo "✅ 配置已生效（未提供验证域名/IP，跳过可达性验证）"; return 0; }
  echo "解析 $VERIFY_DOMAIN:"; getent ahosts "$VERIFY_DOMAIN" | head -1 || true
  got="$(curl -sS -o /dev/null -w '%{http_code} %{remote_ip}' --max-time 12 "https://$VERIFY_DOMAIN/" || echo '000 -')"
  echo "访问 $VERIFY_DOMAIN -> $got"
  if [ "${got%% *}" = "200" ] && printf '%s' "$got" | grep -qF "$VERIFY_EXPECT_IP"; then
    echo "✅ 修复成功：$VERIFY_DOMAIN 已可达（$got）"
  else
    echo "⚠️ 未达预期（当前 $got，期望 200 $VERIFY_EXPECT_IP）。" >&2
    echo "   若仍解析为 198.18/2001:2 假 IP，请在 Clash Verge 重新激活一次订阅让 Merge 生效。" >&2
    exit 2
  fi
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then main "$@"; fi