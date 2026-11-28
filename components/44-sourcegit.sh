#!/usr/bin/env bash
# component: sourcegit — SourceGit（开源 Git GUI，优先 GitHub 最新 .deb）
set -uo pipefail
ID=sourcegit; TYPE=github; ORDER=44; DESC="SourceGit（GitHub 最新）"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../lib" && pwd)/common.sh"
body(){
  have sourcegit && { skip "sourcegit 已装"; return 0; }
  gh_latest_deb sourcegit-org/sourcegit 'sourcegit_.*_amd64\.deb'
}
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then component_main; fi