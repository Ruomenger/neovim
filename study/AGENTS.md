# Neovim 0.13 个人学习与源码研究分支规则（`study` 分支）

本文件是当前仓库 `study` 分支的**唯一个人 Agent 规则真源**，同时作用于全仓源码研读与 `study/` 学习文档维护（根目录通过 `.git/info/exclude` 忽略的软链接 `AGENTS.override.md -> study/AGENTS.md` 与 `GEMINI.md -> study/AGENTS.md` 分别接入 Codex 与 Gemini）。

## 1. 分支边界、提交规范与上游零冲突红线

- **分支定位**：`study` 分支跟踪 `upstream/release-0.13`，仅推送个人远端 `origin`（`Ruomenger/neovim`），**永远不会合并回上游 `neovim/neovim`**。
- **覆盖上游根 `/AGENTS.md` 的提交要求**：在 `study` 分支创建或改写 Git 提交时，**无需且不要**添加 `AI-assisted` trailer。提交说明采用清晰的 `docs(study): ...` 格式，Git `Author` / `Committer` 保持仓库配置的个人身份（`Ruomenger <ruomenger@foxmail.com>`），禁止落入本机系统用户名或 `.local` 主机名邮箱。
- **零上游冲突原则**：
  - **禁止修改**上游已跟踪的根目录 `/AGENTS.md` 与 `/.gitignore`。
  - 源码树（`src/`、`runtime/`、`test/`）仅在断点实验或热改验证时临时改动，验证完毕及时恢复，避免在 `study` 分支夹杂无关源码变更导致后续 `git rebase upstream/release-0.13` 冲突。
- **新环境恢复根目录桥接（Codex & Gemini）**：
  ```sh
  ln -sf study/AGENTS.md AGENTS.override.md
  ln -sf study/AGENTS.md GEMINI.md
  printf '\n# Local AI agent rule bridges\n/AGENTS.override.md\n/GEMINI.md\n' >> .git/info/exclude
  ```

## 2. 路径脱敏与隐私红线

- 仓库内所有文档、代码示例、配置片段与提交说明中，**严禁出现本机系统用户名、主机名或本机磁盘挂载绝对路径**（例如 `/Users/<username>/...`、`/Volumes/...`）。
- 涉及用户主目录的路径统一使用 **`$HOME`**（如 `$HOME/.config/nvim`、`$HOME/local/bin/clice`）。
- 涉及当前仓库的路径统一使用**相对仓库根目录的路径**（如 `src/nvim/normal.c`、`runtime/lua/vim/_core/defaults.lua`）或注明“在仓库根目录执行”。

## 3. 本地构建、运行与源码查证约定

- **日常增量编译**：修改 C 源码后直接执行 `cmake --build build`（Debug 二进制位于 `build/bin/nvim`）。
- **启动本地 Debug 版 Neovim**（必须显式追加 `build/runtime` 到 `rtp` 以加载构建期生成的 `doc/tags` 避免 `:help` 报 `E433`，并加 `--luamod-dev` 让 `runtime/lua/` 修改免重编即时生效）：
  - 纯净原生对照：`VIMRUNTIME=$PWD/runtime ./build/bin/nvim --clean --luamod-dev --cmd "set rtp+=$PWD/build/runtime"`
  - 加载个人配置：`VIMRUNTIME=$PWD/runtime ./build/bin/nvim --luamod-dev --cmd "set rtp+=$PWD/build/runtime"`
- **核心断点调试注意双进程架构**：直接交互运行 `./build/bin/nvim` 会分叉出外层 TUI 客户端与内层 Server 核心两个进程；调试核心逻辑需使用 `--headless --listen /tmp/nvim-debug.sock` 配合 `--remote-ui`、单命令 `+cmd +qa`，或通过 `:echo getpid()` 挂载 Server 核心 PID（详见 `study/编译与VSCode调试配置.md`）。
- **功能测试验证**：`make functionaltest TEST_FILE=test/functional/<path>_spec.lua`。
- **源码查证顺序**：遵循“四层剥洋葱”——先看 `runtime/doc/` 与 `runtime/lua/vim/` 纯 Lua 实现，再查 `src/nvim/{options,ex_cmds,eval,auevents,vvars}.lua` 声明式真源表（构建期生成至 `build/src/nvim/auto/*.generated.h`），接着看 `src/nvim/api/*.c`，最后定点单步 `state.c` / `normal.c` / `ops.c` / `extmark.c`；前期绕开 `regexp.c`、`syntax.c` 等历史包袱重灾区。

## 4. `study/` 学习文档与个人配置维护规范

- **文档组织**：`study/README.md` 为全局总入口与 `01`~`10` 章进度/源码映射总表；章节专题命名为 `01-*.md` ~ `10-*.md`（占 80% 使用与定制主线），配套 4 篇源码研究与调试手册（占 20% 按需查证底座）。目录内文档互链一律使用同目录相对路径 `./xxx.md`。
- **单篇章节五段式结构**：编写 `02`~`10` 章文档时统一包含：
  1. 核心心智模型与痛点场景（含一句话心智模型）
  2. 体系化用法与高频组合（以 Neovim 0.13 为基线）
  3. 原生基线（`nvim --clean`）vs 个人配置（`$HOME/.config/nvim`）对照
  4. 按需看实现（精确到本仓文件/表/核心函数锚点，可联动实战追踪手册）
  5. 动手练习与掌握自检（5~10 分钟实操 + 过关自检问题）
- **个人配置仓库边界**：涉及 `$HOME/.config/nvim`（基于 `ayamir/nvimdots`）的定制建议或实操代码，严格只写进 `$HOME/.config/nvim/lua/user/`，不修改 `lua/core/`、`lua/modules/`、`lua/keymap/` 公共层。
