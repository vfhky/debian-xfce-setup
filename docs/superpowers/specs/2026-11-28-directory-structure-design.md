# 目录结构设计（按生命周期角色分层）

> 状态：草案，待业主 review。日期：2026-11-28。

## 意图 / 为什么

现有结构（编排器 / lib / components / profiles + 根入口脚本）本身健康，唯一「设计气味」是**「非安装流程的装后运维/修复脚本」没有归宿**：`clash-fix-tailnet-fakeip.sh` 这类脚本不属于安装组件，而临时加的 `scripts/` 缺 charter，`init-nvidia-driver.sh` 又因被组件调用而留在根。业主定调「长远考虑」，故现在把会持续增长的边界一次划清，而非只挪一个文件。

## 目标 / 非目标 / 反目标

- 目标：按生命周期角色分层，根目录只留入口；给「安装」与「装后运维」两条会增长的轴各一个自解释的家。
- 非目标：不改 `init.sh` 编排逻辑、不改组件契约、不引入新框架/依赖、不动历史 docs。
- 反目标（做了就算失败）：为单文件过度造层、统一 install+ops 成「动作模型」等过度设计；破坏 `--dry-run` 零副作用与三态汇总。

## 约束

- 公开仓库：不含隐私/密钥（见 CLAUDE.md）。
- 简单优先、外科手术式改动；沿用现有 bash + `lib/common.sh` 风格。
- `init.sh` 组件发现为 `ls -1 components/*.sh`（非递归）——`components/helpers/` 不会被误当组件，是方案成立的前提。
- 提交前 `tests/t*.sh` 全绿。

## 方案（已选）

考虑过三条，选**方案 1**：

1. **按生命周期角色分层（选中）**：根=入口；`components/`=安装单元（私有助手进 `components/helpers/`）；`scripts/`=装后运维；`lib/`=共享库；`profiles/`=组合。边界自解释、扩展位清晰。代价：移 1 文件 + 改 5 处活引用 + 文档。
2. 轻量：只给 `scripts/` 立 charter，根不动。零重构，但边界靠约定解释、不自解释。落选：不满足「长远」。
3. 统一「动作」模型（install/ops 同一 runner）。最通用但过度设计，违背简单优先。否决。

## 定稿的「怎么做」

目标结构：

```
.
├── init.sh                     # 唯一入口 / 编排器（逻辑不变）
├── init-system.sh              # 兼容 shim → init.sh
├── lib/                        # 共享库(SSOT)
├── components/
│   ├── NN-*.sh                 # 安装单元（被 init.sh 编排）
│   └── helpers/                # 组件私有助手（非递归 glob，不被当组件）
│       └── init-nvidia-driver.sh
├── profiles/                   # 安装组合
├── scripts/                    # 装后运维/修复（手动跑，非安装流程）
│   └── clash-fix-tailnet-fakeip.sh
├── tests/  docs/  claude/
└── README.md  SOFTWARE.md  CLAUDE.md  .gitignore
```

我的call（可推翻）：

- 运维目录名用 `scripts/`（约定俗成），非 `ops/`。
- `init-nvidia-driver.sh` → `components/helpers/init-nvidia-driver.sh`；`50-nvidia.sh` 的 `drv=` 路径同步；文件头注释用法路径同步。
- README 结构表 + 「init-nvidia-driver.sh 说明」段、SOFTWARE 两处引用同步为新路径。
- `init.sh` 不改（非递归 glob 已天然隔离 helpers）。
- 历史 docs（`docs/superpowers/{specs,plans}/2026-11-26-*`）保留不动。
- 在 README 写明三类 charter：components=安装单元 / components/helpers=组件私有助手 / scripts=装后运维。

## 留给实现者

- 按 TDD：先确认/补测试（`t07` 的 `init-nvidia-driver.sh --dry-run` 断言在新路径下仍绿；可选给 `components/helpers/*.sh` 加 `bash -n`），再移动文件、改引用。
- 收尾跑 `tests/t*.sh` 全绿；按原子提交拆分（移动+引用改动同一逻辑提交；README/SOFTWARE 文档同提交或紧随）。