# Neovim 0.13 个人学习与源码研究分支规则（`study` 分支）

本文件是当前仓库 `study` 分支的**唯一个人 Agent 规则真源**，同时作用于全仓源码研读与 `study/` 学习文档维护（根目录通过 `.git/info/exclude` 忽略的软链接 `AGENTS.override.md -> study/AGENTS.md` 与 `GEMINI.md -> study/AGENTS.md` 分别接入 Codex 与 Gemini，因此本文件必须始终保持在 `study/AGENTS.md` 原路径）。

## 1. 分支边界、提交规范与上游零冲突红线

- **分支定位**：`study` 分支跟踪 `upstream/release-0.13`，仅推送个人远端 `origin`（`Ruomenger/neovim`），**永远不会合并回上游 `neovim/neovim`**。
- **覆盖上游根 `/AGENTS.md` 的提交要求**：在 `study` 分支创建或改写 Git 提交时，**无需且不要**添加 `AI-assisted` trailer。提交说明采用清晰的 `docs(study): ...` 格式，Git `Author` / `Committer` 保持仓库配置的个人身份（`Ruomenger <ruomenger@foxmail.com>`），禁止落入本机系统用户名或 `.local` 主机名邮箱。
- **零上游冲突原则**：
  - **禁止修改**上游已跟踪的根目录 `/AGENTS.md` 与 `/.gitignore`。
  - 源码树（`src/`、`runtime/`、`test/`）仅在断点实验或热改验证时临时改动，验证完毕及时恢复，避免在 `study` 分支夹杂无关源码变更导致后续 `git rebase upstream/release-0.13` 冲突。
- **新环境一键恢复本地配置与根目录桥接**：
  直接执行 [`./study/configs/sync-local.sh --apply`](./configs/sync-local.sh)（自动将 `study/configs/` 下的 `.vscode/` 与 `.clice/` 模板展开 `$HOME` 同步到仓库根目录，并幂等创建 `AGENTS.override.md`、`GEMINI.md` 软链接及 `.git/info/exclude` 忽略项）。提交前可运行 `./study/configs/sync-local.sh --check` 自动校验链接与路径脱敏。

## 2. 路径脱敏与隐私红线

- 仓库内所有文档、代码示例、配置片段与提交说明中，**严禁出现本机系统用户名、主机名或本机磁盘挂载绝对路径**（例如 `/Users/<username>/...`、`/Volumes/...`）。
- 涉及用户主目录的路径在命令、配置与正文叙述中**统一使用 `$HOME`**（如 `$HOME/.config/nvim`、`$HOME/local/bin/clice`、`$HOME/.local/state/nvim`），避免混用 `~/` 与 `$HOME/`。
- 涉及当前仓库的路径统一使用**相对仓库根目录的路径**（如 `src/nvim/normal.c`、`runtime/lua/vim/_core/defaults.lua`）或注明“在仓库根目录执行”。

## 3. 本地构建、运行与测试命令速查

- **日常增量编译**：`cmake --build build`（Debug 二进制位于 `build/bin/nvim`）。
- **启动本地 Debug 版 Neovim**（`E433` 标签索引与 TUI/Server 双进程调试机制的完整原理见 [`internals/01-编译与VSCode调试环境.md`](./internals/01-编译与VSCode调试环境.md)）：
  - 纯净原生对照：`VIMRUNTIME=$PWD/runtime ./build/bin/nvim --clean --luamod-dev --cmd "set rtp+=$PWD/build/runtime"`
  - 加载个人配置：`VIMRUNTIME=$PWD/runtime ./build/bin/nvim --luamod-dev --cmd "set rtp+=$PWD/build/runtime"`
- **功能测试验证**：`make functionaltest TEST_FILE=test/functional/<path>_spec.lua`。
- **源码查证顺序**：遵循 [`internals/02-源码研究方法与双工具流.md`](./internals/02-源码研究方法与双工具流.md) 的四层剥洋葱梯度（`runtime/lua/vim/` → `src/nvim/*.lua` 元数据表 → `src/nvim/api/*.c` → 核心状态机 C 模块），工程生成规约查 [`internals/03-源码地图与命名惯例速查.md`](./internals/03-源码地图与命名惯例速查.md)。

## 4. `study/` 目录分层、单一真源与章节写作规范

### 4.1 目录职责与单一真源（SSOT）边界

- **`study/README.md`**：全局导航、双仓库定位、四级排障路径、`01`~`10` 章进度与源码/测试映射总表（不重复粘贴写作模板）。
- **`study/AGENTS.md`（本文）**：分支/提交/脱敏规则、标准命令速查与单篇章节写作规范的唯一真源。
- **`study/chapters/01-*.md` ~ `10-*.md`**：80% 体系化使用与个人配置主线。文件名保持“两位序号 + 精简主题（12~16 字以内）”格式；篇首仅写本章验证基线与目标，不再重复粘贴双仓库长段背景。
- **`study/internals/01-*.md` ~ `04-*.md`**：20% 源码研究与调试底座，按阅读动线编号：
  - `01-编译与VSCode调试环境.md`：编译、`E433`、双进程架构与调试姿势的唯一详述真源；
  - `02-源码研究方法与双工具流.md`：读码三条铁律、双编辑器分工与 Stage 0~4 路线的唯一真源；
  - `03-源码地图与命名惯例速查.md`：目录职责、`*.generated.h` 生成体系、核心结构体与命名黑话字典；
  - `04-核心源码链路追踪实战.md`：固定收录 **5 条入门通识骨架链路**；后续 `02`~`10` 章推进时新增的模块专项小实验直接写入对应 `chapters/0X-*.md` 的第 4 节，避免 `04-*` 无限膨胀。
- **`study/configs/`**：存放 `.vscode/*.json` 与 `.clice/clice.local.toml` 真实脱敏模板及 `sync-local.sh` 同步校验脚本；文档正文不再内嵌整份大段 JSON/TOML 配置。
- **相对链接约定**：`study/` 内文档互链一律使用相对路径（如 `./chapters/01-...md`、`../internals/01-...md`）。

### 4.2 单篇专题章节（`chapters/01`~`10`）五段式结构

编写每一章专题文档时，统一按以下五部分组织，确保“学完就能用、配置看得懂、底层查得到”：

1. **核心心智模型与痛点场景**：这项机制解决什么实际编辑/开发问题；纠正以前碎片化用 Vim 时的常见误解，给出清晰的一句话心智模型。
2. **体系化用法与高频组合（0.13 基线）**：提炼正交规律与高频组合（不堆砌冷门命令词典），标注 Neovim 0.13 值得直接用起来的现代改进。
3. **原生基线（`nvim --clean`）vs 个人配置（`$HOME/.config/nvim`）对照**：对比纯原生表现与当前 `nvimdots` + `lua/user/` 下的实际按键/插件封装；说明如需调整应落 `lua/user/` 的哪个文件。
4. **按需看实现（源码查证锚点）**：列出对应的 `:help` 精确标签，以及本仓库中的关键文件、元数据表或核心函数，解释 1~2 个“知其所以然”的底层关键设计（通识链路直接链向 [`internals/04-核心源码链路追踪实战.md`](./internals/04-核心源码链路追踪实战.md)，本章专属小实验直接写在本节）。
5. **动手练习与掌握自检**：设计在当前源码仓库或测试文本上 5~10 分钟可完成的实操练习、常见排障命令与 5 道过关自检题。

### 4.3 个人配置仓库修改边界

涉及 `$HOME/.config/nvim`（基于 `ayamir/nvimdots`）的定制建议或实操代码，严格只写进 `$HOME/.config/nvim/lua/user/`，不修改 `lua/core/`、`lua/modules/`、`lua/keymap/` 公共层。
