# 01 本地 Debug 编译与 VS Code（clice + CodeLLDB）调试环境

> - **定位**：`internals/` 系列第 `01` 篇，作为本地 Debug 构建、`E433` 标签索引坑、TUI/Server 双进程架构及 VS Code `clice` + `CodeLLDB` 调试工作流的**唯一环境真源**（总览见 [`../README.md`](../README.md)，方法论接续 [`./02-源码研究方法与双工具流.md`](./02-源码研究方法与双工具流.md)）。
> - **配置模板与一键同步**：仓库根目录 `.gitignore` 忽略了 `/.vscode/`，`.clice/.gitignore` 也忽略了 `.clice/clice.local.toml`。全部真实配置模板已抽离至 [`../configs/`](../configs/sync-local.sh)，不再大段内嵌于本文，通过 `sync-local.sh` 一键双向同步。

---

## 1. 环境基线与前置依赖

### 1.1 系统与编译工具链（macOS Apple Silicon `arm64`）
- **编译器与调试器**：Xcode Command Line Tools（`AppleClang` `/usr/bin/cc`）、`lldb`
- **构建依赖**（Homebrew）：
  ```sh
  brew install ninja cmake gettext curl ccache git
  ```

### 1.2 VS Code 扩展与本地服务
- **语言服务器**：`clice-io.clice`（本机独立安装于 `$HOME/local/bin/clice`）
- **LLDB 调试器**：`vadimcn.vscode-lldb`（CodeLLDB）
- **TOML 配置校验**：`tamasfe.even-better-toml`（按 Schema 校验补全 `clice.local.toml`）

---

## 2. 源码 Debug 编译流程

### 2.1 首次编译或跨大版本切分支重编

CMake 会在 `build/CMakeCache.txt` 中缓存大量配置与文件列表；跨版本切分支（如 `0.12 -> 0.13` 升级捆绑依赖版本）或增删 `runtime/` 文件后，务必先彻底清理再构建：

```sh
# 在仓库根目录执行
# 1. 清除旧的 .deps 与 build 缓存（保留 .vscode 与 .clice）
make distclean

# 2. 拉取并编译第三方捆绑依赖（LuaJIT、libuv、luv、tree-sitter 及内置 parser、utf8proc、unibilium 等）
make deps

# 3. 以 Debug 模式（-g 无优化，保留完整 DWARF 符号）编译 Neovim 本体与运行时生成物
make CMAKE_BUILD_TYPE=Debug
```

### 2.2 日常修改 C 源码后的增量编译

日常只改了 `src/nvim/*.c` 或 `*.h` 时，无需重跑 `make distclean`，直接调用 Ninja 增量构建（秒级完成，VS Code 中默认构建快捷键 **`Cmd+Shift+B`**）：

```sh
cmake --build build
```

### 2.3 关键构建产物速查

| 路径 | 作用说明 |
|---|---|
| `build/bin/nvim` | 带完整 DWARF 调试符号的可执行文件（`./build/bin/nvim --version` 显示 `Build type: Debug`） |
| `build/compile_commands.json` | CMake 导出的编译数据库，`clice` 与 `clangd` 据此解析编译宏、头文件路径与目标架构 |
| `build/src/nvim/auto/*.generated.h`、`build/include/*.generated.h` | 构建期由 `src/gen/` 扫描 C 源码与元数据表自动生成的函数原型与分发表头文件（详见 [`03-源码地图与命名惯例速查.md`](./03-源码地图与命名惯例速查.md) §2） |
| `build/runtime/doc/tags` | 构建期由 `src/gen/gen_helptags.lua` 扫描生成的 `:help` 标签索引（**源码树 `runtime/doc/` 下无此文件**） |

---

## 3. 本地直接运行与两个必知避坑点

### 坑 1：只设 `VIMRUNTIME=./runtime` 时执行 `:help` 报 `E433: No tags file`

- **成因**：帮助文档正文（`*.txt`）在源码树 `runtime/doc/`，但标签索引文件 `doc/tags` 构建在 `build/runtime/doc/tags`；而 `build/runtime/` 下只有 `doc/`、`pack/`、`syntax/vim/generated.vim` 三项生成物，并非完整 runtime，不能单独赋给 `VIMRUNTIME`。
- **正确启动命令**：`VIMRUNTIME` 指向源码树 `runtime`，同时通过 `--cmd` 把 `build/runtime` 追加进 `'runtimepath'`，并加上 `--luamod-dev` 让源码树 `runtime/lua/` 下的内置 Lua（含默认打包进二进制的 `vim._core.*`）修改免重编即时生效：

```sh
# 在仓库根目录执行
# 1. 隔离个人 $HOME/.config/nvim，启动纯净原生 Debug 版
VIMRUNTIME=$PWD/runtime ./build/bin/nvim --clean --luamod-dev --cmd "set rtp+=$PWD/build/runtime"

# 2. 加载本机 $HOME/.config/nvim 个人配置启动 Debug 版
VIMRUNTIME=$PWD/runtime ./build/bin/nvim --luamod-dev --cmd "set rtp+=$PWD/build/runtime"
```

### 坑 2：TUI 客户端与 Server 核心的“双进程”架构

直接在终端交互启动 `./build/bin/nvim` 时，操作系统里会出现**两个同名 `nvim` 进程**（分叉源码见 `src/nvim/main.c` 的 `if (use_builtin_ui && !remote_ui)`）：
1. **外层 TUI 客户端进程**：仅负责终端输入采集与网格画面渲染（`ui_client_run`）；
2. **内层 Nvim Server 子进程（`--embed`）**：真正运行 `normal_execute`、Ex 命令解析、Buffer 管理、Lua 虚拟机与事件循环的核心进程。

若用调试器直接启动交互式 TUI 进程，打在核心编辑逻辑上的断点**永远不会命中**。调试核心进程必须采用 §5 的 **Headless `--listen` + `--remote-ui`**、**`+cmd` 单命令直跑** 或 **Attach 核心 PID（`:echo getpid()`）** 方式。

---

## 4. `clice` 与 VS Code 配置同步及关键设计说明

### 4.1 一键应用、回收与校验（`study/configs/sync-local.sh`）

所有本地开发配置统一维护在 `study/configs/` 下，在仓库根目录通过 [`sync-local.sh`](../configs/sync-local.sh) 管理：

```sh
# 1. 新环境或 git clean 后：将模板展开真实 $HOME 同步到 .vscode/ 与 .clice/，并补齐根目录 Agent 软链接
./study/configs/sync-local.sh --apply

# 2. 本地调优了 .vscode/*.json 或 .clice/clice.local.toml 后：自动将本机绝对路径脱敏为 $HOME 回收到 study/configs/
./study/configs/sync-local.sh --capture

# 3. 提交前自检：扫描 study/ 全部文档与配置，校验相对链接/锚点有效且无本机隐私路径残留
./study/configs/sync-local.sh --check
```

### 4.2 各配置文件职责与防坑要点

| 配置模板文件 | 目标落盘路径 | 关键设计原因与防坑点 |
|---|---|---|
| [`clice.local.toml`](../configs/clice/clice.local.toml) | `.clice/clice.local.toml` | 1. **显式设 `clang_tidy = false`**：仓库根 `.clang-tidy` 开了 `Checks: *` 与 `WarningsAsErrors: '*'` 且含伪注释，开启实时 lint 会把新版 LLVM 检查项全标红报错；<br>2. **三段规则分层**：`.deps/**` 跳过函数体与后台索引，`build/**` 关闭独立索引（由 `clice` 自动借用包含方 `src/nvim/*.c` 编译上下文解析 `*.generated.h`），主项目绑定 `build/compile_commands.json`；<br>3. 开启 `hover.layout = true` 悬停展示结构体字节大小、偏移量与 Padding。 |
| [`settings.json`](../configs/vscode/settings.json) | `.vscode/settings.json` | 启用 `clice` 的同时，**必须显式禁用 `clangd`、`cpptools` IntelliSense 与 `cmake.configureOnOpen`**——否则 VS Code CMake Tools 打开目录时会在后台直接调 `cmake`，冲掉 `Makefile` 预设的 `.deps` 依赖路径！ |
| [`extensions.json`](../configs/vscode/extensions.json) | `.vscode/extensions.json` | 推荐 `clice`、`vscode-lldb`、`even-better-toml`，并将 `vscode-clangd` 列入工作区 `unwantedRecommendations` 防止双 LSP 抢占。 |
| [`launch.json`](../configs/vscode/launch.json) | `.vscode/launch.json` | 预置 5 套 `CodeLLDB` 调试方案：Headless `--clean` 监听、Headless 加载 `$HOME/.config/nvim` 监听、`+cmd +qa` 单条 Ex 命令快进、按进程选择器 Attach、按 `:echo getpid()` 精确输入核心 PID Attach。 |
| [`tasks.json`](../configs/vscode/tasks.json) | `.vscode/tasks.json` | 预置 6 项配套任务：默认增量构建（`Cmd+Shift+B`）、调试前自动清理残留 `/tmp/nvim-debug.sock` 并增量编译、一键拉起 `--remote-ui` 连接调试核心、启动纯净 Debug Nvim、运行指定 `functionaltest`、执行 `clice index` 离线预热。 |

### 4.3 `clice` 命令行核验与离线索引预热

首次编译完或大范围切分支重编后，可预热一次持久化索引（约 7 秒完成 210 个编译单元、6.7 万符号索引，之后开 VS Code 零等待）：

```sh
# 在仓库根目录执行
$HOME/local/bin/clice command src/nvim/normal.c
$HOME/local/bin/clice index
```

> **非自包含头文件跳转技巧**：直接打开 `build/src/nvim/auto/*.generated.h` 或 `src/nvim/*_defs.h` 时，`clice` 会自动关联包含它的 `.c` 编译上下文；如需切换宿主源文件，右键菜单选择 **`Switch Compilation Context`**。

---

## 5. 三种常用断点调试姿势与测试命令

### 5.1 三种断点调试姿势

1. **姿势一（交互按键主力）：Headless 启动 + `--remote-ui` 交互触发**
   - 在目标源码（如 `src/nvim/main.c` 或 `src/nvim/normal.c:normal_execute`）打好断点；
   - 调试面板选择 **`(CodeLLDB) Launch Nvim 核心 (--headless --clean，可断 main 启动链)`**（测个人配置选第 2 项），按 **`F5`**；
   - 按 `Cmd+Shift+P` → `Tasks: Run Task` → 选择 **`ui: 连接调试中的 Headless Nvim (--remote-ui)`**，在弹出的集成终端里敲按键即可精确命中断点（实操见 [`04-核心源码链路追踪实战.md`](./04-核心源码链路追踪实战.md) 链路四、五）。
2. **姿势二（冒号命令最快）：单条 Ex 命令快进单步**
   - 追踪 `:help multicursor`、`:set diffopt+=...` 等 Ex 命令时，打好断点后选 **`(CodeLLDB) Launch 单步执行单条 Ex 命令后退出 (+cmd)`** 按 **`F5`**，填入命令回车即达，无需连接 UI（实操见链路二、三）。
3. **姿势三（排查现场）：Attach 外部已打开的本地 Nvim 核心**
   - 在外部终端已打开的 `build/bin/nvim` 中执行 `:echo getpid()` 获取 **Server 核心 PID**（切勿误选外层 TUI 客户端或 `vscode-neovim` 进程）；
   - 选 **`(CodeLLDB) Attach Nvim 核心（输入 PID）`** 按 **`F5`** 填入该 PID 即可挂载。

### 5.2 功能测试验证命令

```sh
# 在仓库根目录执行
# 运行单个功能测试文件（改码后最快回归验证手段）
make functionaltest TEST_FILE=test/functional/editor/mcursor_spec.lua

# 按用例名关键字过滤运行（通过 BUSTED_ARGS 传 -t）
make functionaltest TEST_FILE=test/functional/example_spec.lua BUSTED_ARGS="-t 'screen test'"
```
