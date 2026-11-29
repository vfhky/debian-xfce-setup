# 目录结构分层 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 按生命周期角色把仓库分层——根只留入口，`init-nvidia-driver.sh` 归入 `components/helpers/`，`scripts/` 正式化为装后运维目录。

**Architecture:** 纯结构重构，不改 `init.sh` 编排逻辑（其组件发现为非递归 `ls components/*.sh`，`components/helpers/` 天然不被当组件）。移动 1 个文件 + 同步全部活引用 + 文档 charter。

**Tech Stack:** bash；现有 `lib/common.sh` 契约与 `tests/t*.sh` 测试。

**Spec:** `docs/superpowers/specs/2026-11-28-directory-structure-design.md`

## Global Constraints

- 公开仓库：不得引入隐私/密钥/个人路径（CLAUDE.md 第四节）。
- 简单优先、外科手术式改动；不改组件契约、不引入依赖、不动历史 docs（`docs/superpowers/{specs,plans}/2026-11-26-*`）。
- 提交前 `for t in tests/t*.sh; do bash "$t" || exit 1; done` 必须全绿（用 `t*` 以含 t10）。
- 原子提交；只 `git add <具体文件>`，禁 `git add -A/.`；提交信息 `type(scope): 摘要`，**不加任何 AI trailer（Co-Authored-By / Generated with）**。

## Review Focus

- 移动后 helper 仍可独立运行：由 `bash -n`（语法）+ 自包含性（无相对路径 / 不 source 其他文件）保证；helper 的 `--dry-run` 需 root 且会改 apt 源，并非零副作用，故不在自动化测试内真跑 → Task 1 用 `bash -n` 断言。
- `init.sh --list` 不得把 helper 当组件列出（glob 若被改成递归会回归）→ Task 1 `hasnt init-nvidia-driver`。
- `50-nvidia` dry-run 必须转发到**新路径**而非残留根路径 → Task 1 断言新路径子串。
- 活文件里不得残留旧根路径 `REPO_ROOT/init-nvidia-driver.sh` / README 旧路径 → Task 1 grep 断言。

---

### Task 1: 迁移 helper 并重接引用

**Files:**
- Move: `init-nvidia-driver.sh` → `components/helpers/init-nvidia-driver.sh`
- Modify: `components/50-nvidia.sh:7`（`drv=` 路径）
- Modify: `components/helpers/init-nvidia-driver.sh:3,7-8`（头注释用法路径）
- Modify: `README.md:15,46,53-54`、`SOFTWARE.md:65,74`（路径引用）
- Test: `tests/t08-integration.sh`、`tests/t07-script-components.sh`

**Interfaces:**
- Produces: 文件 `components/helpers/init-nvidia-driver.sh`（可执行、standalone 可跑）；`50-nvidia` 的 `drv="$REPO_ROOT/components/helpers/init-nvidia-driver.sh"`。

- [ ] **Step 1: 写失败测试（结构断言）**

在 `tests/t08-integration.sh` 末尾（`exit "$fail"` 前）加：

```bash
# helper 已迁入 components/helpers/，且不被 --list 当组件
[ -f components/helpers/init-nvidia-driver.sh ]; asrt "helper at components/helpers" $?
[ ! -f init-nvidia-driver.sh ]; asrt "old root helper removed" $?
bash -n components/helpers/init-nvidia-driver.sh; asrt "helper syntax" $?
out=$(bash init.sh --list 2>&1); hasnt "$out" "init-nvidia-driver"; asrt "helper NOT listed as component" $?
```

并把 `tests/t07-script-components.sh:16` 的断言改为新路径：

```bash
has "$out" "components/helpers/init-nvidia-driver.sh --dry-run"; asrt "nvidia forwards --dry-run (new path)" $?
```

- [ ] **Step 2: 跑测试确认失败**

Run: `bash tests/t08-integration.sh; bash tests/t07-script-components.sh`
Expected: FAIL（`components/helpers/init-nvidia-driver.sh` 不存在；t07 新路径子串缺失）

- [ ] **Step 3: 移动文件并改引用**

```bash
mkdir -p components/helpers
git mv init-nvidia-driver.sh components/helpers/init-nvidia-driver.sh   # 若未跟踪则用 mv
```
改 `components/50-nvidia.sh:7` → `local drv="$REPO_ROOT/components/helpers/init-nvidia-driver.sh"`；
改 helper 头注释里的 `sudo bash init-nvidia-driver.sh` → `sudo bash components/helpers/init-nvidia-driver.sh`；
README/SOFTWARE 中 `init-nvidia-driver.sh` 路径同步为 `components/helpers/init-nvidia-driver.sh`。

- [ ] **Step 4: 跑测试确认通过**

Run: `for t in tests/t*.sh; do bash "$t" || exit 1; done`
Expected: 全 PASS（含 t07/t08 新断言）

- [ ] **Step 5: 提交**

```bash
git add components/helpers/init-nvidia-driver.sh components/50-nvidia.sh README.md SOFTWARE.md tests/t07-script-components.sh tests/t08-integration.sh
git commit -m "refactor(components): 迁入 components/helpers/，根目录只留入口"
```
（`init-nvidia-driver.sh` 旧路径的删除由 `git mv` 记录；若用 `mv` 则额外 `git add -u init-nvidia-driver.sh`。）

### Task 2: 文档化三类 charter

**Files:**
- Modify: `README.md`（结构表后新增「目录职责」小节）

**Interfaces:**
- Consumes: Task 1 定稿的目录结构。

- [ ] **Step 1: 写「目录职责」小节**

在 README「## 结构」表之后加：

```markdown
## 目录职责（charter）

- `components/NN-*.sh`：**安装单元**，由 `init.sh` 编排（有 ID/TYPE/ORDER/DESC）。
- `components/helpers/`：**组件私有助手**（被某组件调用、也可单独跑），非递归 glob 不被当组件。
- `scripts/`：**装后运维/修复脚本**，手动跑、非安装流程（如 clash fake-ip 修复）。
- `lib/`：共享库（SSOT）；`profiles/`：安装组合；根目录 `.sh`：入口/兼容 shim。
```

- [ ] **Step 2: 校验无残留旧路径**

Run: `grep -rn 'REPO_ROOT/init-nvidia-driver\|^| .init-nvidia-driver' --include='*.sh' --include='*.md' --exclude-dir=docs .`
Expected: 无输出（活文件已全部指向新路径；历史 docs 与 plan 自身都在 docs/ 下，已排除）

- [ ] **Step 3: 跑测试确认仍绿**

Run: `for t in tests/t*.sh; do bash "$t" || exit 1; done`
Expected: 全 PASS

- [ ] **Step 4: 提交**

```bash
git add README.md
git commit -m "docs: 明确 components/helpers 与 scripts 目录职责"
```