# Neovim 本地 Debug 编译与 VS Code（clice + CodeLLDB）阅读调试配置

本文档记录在 macOS（Apple Silicon `arm64`）上基于 `study` 分支（跟踪 `release-0.13`）编译 Debug 版 Neovim，并使用 VS Code 配合 **clice** 语言服务器与 **CodeLLDB** 阅读、单步调试源码的完整配置。

> 说明：仓库根目录 `.gitignore` 忽略了 `/.vscode/`，`.clice/.gitignore` 也默认忽略了 `.clice/clice.local.toml` 及索引缓存。将完整配置与原理沉淀在本目录，便于跨机器复现或在 `make distclean` / `git clean` 后快速恢复。

---

## 1. 环境基线与前置依赖

### 1.1 系统与编译工具链
- **编译器与调试器**：Xcode Command Line Tools（`AppleClang` `/usr/bin/cc`）、`lldb`
- **构建依赖**（Homebrew）：
  ```sh
  brew install ninja cmake gettext curl ccache git
  ```

### 1.2 VS Code 扩展与本地服务
- **语言服务器**：`clice-io.clice`（本机指定使用独立安装的 `$HOME/local/bin/clice`）
- **LLDB 调试器**：`vadimcn.vscode-lldb`（CodeLLDB）
- **TOML 配置校验**：`tamasfe.even-better-toml`（自动按 Schema 校验补全 `clice.local.toml`）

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

日常只改了 `src/nvim/*.c` 或 `*.h` 时，无需重跑 `make distclean`，直接调用 Ninja 增量构建（秒级完成）：

```sh
cmake --build build
```
（在 VS Code 中按默认构建快捷键 **`Cmd+Shift+B`** 即可触发。）

### 2.3 关键构建产物速查

| 路径 | 作用说明 |
|---|---|
| `build/bin/nvim` | 带完整 DWARF 调试符号的可执行文件（`./build/bin/nvim --version` 显示 `Build type: Debug`） |
| `build/compile_commands.json` | CMake 导出的编译数据库，`clice` 据此解析全部编译宏、头文件路径与目标架构 |
| `build/src/nvim/auto/*.generated.h`<br>`build/include/*.generated.h` | 构建期由 Lua 生成器扫描 C 源码自动生成的函数原型声明与内联头文件（读码跳转高频命中） |
| `build/runtime/doc/tags` | 构建期由 `src/gen/gen_helptags.lua` 扫描生成的 `:help` 标签索引（**源码树 `runtime/doc/` 下无此文件**） |

---

## 3. 本地直接运行与两个必知避坑点

### 坑 1：只设 `VIMRUNTIME=./runtime` 时执行 `:help` 报 `E433: No tags file`

- **成因**：帮助文档正文（`*.txt`）在源码树 `runtime/doc/`，但标签索引文件 `doc/tags` 构建在 `build/runtime/doc/tags`；而 `build/runtime/` 下只有 `doc/`、`pack/`、`syntax/vim/generated.vim` 三项生成物，并非完整 runtime，不能单独赋给 `VIMRUNTIME`。
- **正确启动命令**：`VIMRUNTIME` 指向源码树 `runtime`，同时通过 `--cmd` 把 `build/runtime` 追加进 `'runtimepath'`，并加上 `--luamod-dev` 让源码树 `runtime/lua/` 下的内置 Lua 修改免重编即时生效：

```sh
# 在仓库根目录执行
# 隔离个人 $HOME/.config/nvim，启动纯净原生 Debug 版
VIMRUNTIME=$PWD/runtime ./build/bin/nvim --clean --luamod-dev --cmd "set rtp+=$PWD/build/runtime"

# 加载本机 ~/.config/nvim 个人配置启动 Debug 版
VIMRUNTIME=$PWD/runtime ./build/bin/nvim --luamod-dev --cmd "set rtp+=$PWD/build/runtime"
```

### 坑 2：TUI 客户端与 Server 核心的“双进程”架构

直接在终端交互启动 `./build/bin/nvim` 时，操作系统里会出现**两个同名 `nvim` 进程**：
1. **外层 TUI 客户端进程**：仅负责终端输入采集与网格画面渲染；
2. **内层 Nvim Server 子进程**：真正运行 `normal_execute`、Ex 命令解析、Buffer 管理、Lua 虚拟机与事件循环的核心进程。

若用调试器直接启动交互式 TUI 进程，打在核心编辑逻辑上的断点**不会命中**。调试核心进程必须采用第 5 节的 **Headless `--listen` + `--remote-ui`** 或 **Attach 核心 PID（`:echo getpid()`）** 方式。

---

## 4. VS Code + `clice` 源码阅读配置

### 4.1 `.clice/clice.local.toml`

放在仓库根目录下的 `.clice/clice.local.toml`（`.clice/.gitignore` 自动忽略）：

```toml
#:schema https://docs.clice.io/clice-config.schema.json

poll_seconds = 30

[workers]
foreground = 2
background = "auto"
max = "auto"
background_delay_ms = 2000

[diagnostics]
# Neovim 根目录的 .clang-tidy 开启了 Checks: * 与 WarningsAsErrors: '*'，
# 并用自然语言英文句子充当伪注释；阅读/调试临时改码时若开启实时 clang-tidy，
# 会把新版 LLVM 新增检查项全部渲染为红色编译错误，因此默认关闭。
clang_tidy = false

[documentation]
# Neovim C 源码统一采用 Doxygen 注释（/// @param / @return）
format = "doxygen"

[hover]
show_aka = true
layout = true

# 1. 第三方捆绑依赖（libuv / luajit / treesitter 等）：跳过函数体解析与后台独立索引
[[rules]]
patterns = [".deps/**"]
skip_function_body = true
background_index = false
lint = false
format = false

# 2. 构建期自动生成的非自包含头文件（*.generated.h）：
#    由 clice 的 Compilation Contexts 自动借用包含方 src/nvim/*.c 的上下文解析
[[rules]]
patterns = ["build/**"]
background_index = false
lint = false
format = false

# 3. 项目主规则：绑定 build/compile_commands.json
[[rules]]
compile_commands = ["build"]
```

### 4.2 `.vscode/settings.json`

放在仓库根目录下的 `.vscode/settings.json`。核心要点是启用 `clice` 的同时，在当前工作区**显式关掉 `vscode-clangd`、`cpptools` IntelliSense 以及 `CMake Tools` 的打开自动重配**（否则 CMake Tools 会在后台直接调 `cmake` 覆盖掉 `Makefile` 配置好的 `.deps` 路径）：

```jsonc
{
    "clice.enable": true,
    // 本地落盘时若扩展未自动展开 $HOME，将其替换为实际绝对路径
    "clice.executable": "$HOME/local/bin/clice",

    // 禁用冲突扩展的语言服务与自动 CMake configure
    "clangd.enable": false,
    "C_Cpp.intelliSenseEngine": "disabled",
    "C_Cpp.autocomplete": "disabled",
    "C_Cpp.errorSquiggles": "disabled",
    "cmake.configureOnOpen": false,

    "files.associations": {
        "*.h": "c"
    },
    "[c]": {
        "editor.defaultFormatter": "clice-io.clice"
    },

    "search.exclude": {
        "**/.clice": true,
        "**/.deps/build": true,
        "**/build/CMakeFiles": true
    },
    "files.watcherExclude": {
        "**/.clice/**": true,
        "**/.deps/**": true,
        "**/build/**": true
    }
}
```

### 4.3 `.vscode/extensions.json`

```json
{
    "recommendations": [
        "clice-io.clice",
        "vadimcn.vscode-lldb",
        "tamasfe.even-better-toml"
    ],
    "unwantedRecommendations": [
        "llvm-vs-code-extensions.vscode-clangd"
    ]
}
```

### 4.4 `clice` 命令行验证与离线索引预热

首次编译完或大范围切分支重编后，可在命令行做一次配置核验与全量预索引（约 7 秒完成 210 个编译单元、6.7 万符号索引，之后打开 VS Code 零等待）：

```sh
# 在仓库根目录执行
# 查看单文件最终解析出的 -cc1 命令与命中规则
$HOME/local/bin/clice command src/nvim/normal.c

# 预构建持久化索引到 .clice/
$HOME/local/bin/clice index
```

实用阅读技巧：
- 将鼠标悬停在 `buf_T`、`win_T`、`cmdarg_T` 等核心结构体或字段上，`clice` 会直接展示编译期计算出的 **字节大小、对齐方式、各字段偏移量与内存填充（Padding）**。
- 打开 `build/src/nvim/auto/*.generated.h` 或 `src/nvim/*_defs.h` 这类非自包含头文件时，`clice` 会自动关联包含它的 `.c` 编译上下文；如需切换宿主源文件，可在右键菜单选择 **`Switch Compilation Context`**。

---

## 5. VS Code + CodeLLDB 调试配置与实战流程

### 5.1 `.vscode/launch.json`

涵盖 **Headless 监听启动（纯净 / 个人配置）**、**单命令直跑单步** 与 **运行中进程 Attach** 三类共 5 项配置：

```json
{
    "version": "0.2.0",
    "configurations": [
        {
            "name": "(CodeLLDB) Launch Nvim 核心 (--headless --clean，可断 main 启动链)",
            "type": "lldb",
            "request": "launch",
            "program": "${workspaceFolder}/build/bin/nvim",
            "args": [
                "--headless",
                "--clean",
                "--luamod-dev",
                "--cmd",
                "set rtp+=${workspaceFolder}/build/runtime",
                "--listen",
                "/tmp/nvim-debug.sock"
            ],
            "cwd": "${workspaceFolder}",
            "env": {
                "VIMRUNTIME": "${workspaceFolder}/runtime"
            },
            "preLaunchTask": "debug: 准备调试环境（清 socket + 增量编译）",
            "relativePathBase": "${workspaceFolder}"
        },
        {
            "name": "(CodeLLDB) Launch Nvim 核心 (加载个人 ~/.config/nvim --listen)",
            "type": "lldb",
            "request": "launch",
            "program": "${workspaceFolder}/build/bin/nvim",
            "args": [
                "--headless",
                "--luamod-dev",
                "--cmd",
                "set rtp+=${workspaceFolder}/build/runtime",
                "--listen",
                "/tmp/nvim-debug.sock"
            ],
            "cwd": "${workspaceFolder}",
            "env": {
                "VIMRUNTIME": "${workspaceFolder}/runtime"
            },
            "preLaunchTask": "debug: 准备调试环境（清 socket + 增量编译）",
            "relativePathBase": "${workspaceFolder}"
        },
        {
            "name": "(CodeLLDB) Launch 单步执行单条 Ex 命令后退出 (+cmd)",
            "type": "lldb",
            "request": "launch",
            "program": "${workspaceFolder}/build/bin/nvim",
            "args": [
                "--headless",
                "--clean",
                "--luamod-dev",
                "--cmd",
                "set rtp+=${workspaceFolder}/build/runtime",
                "+${input:nvimExCmd}",
                "+qa"
            ],
            "cwd": "${workspaceFolder}",
            "env": {
                "VIMRUNTIME": "${workspaceFolder}/runtime"
            },
            "preLaunchTask": "build: Neovim (Debug 增量编译)",
            "relativePathBase": "${workspaceFolder}"
        },
        {
            "name": "(CodeLLDB) Attach Nvim 核心（选择进程）",
            "type": "lldb",
            "request": "attach",
            "program": "${workspaceFolder}/build/bin/nvim",
            "pid": "${command:pickMyProcess}",
            "relativePathBase": "${workspaceFolder}"
        },
        {
            "name": "(CodeLLDB) Attach Nvim 核心（输入 PID）",
            "type": "lldb",
            "request": "attach",
            "program": "${workspaceFolder}/build/bin/nvim",
            "pid": "${input:nvimCorePid}",
            "relativePathBase": "${workspaceFolder}"
        }
    ],
    "inputs": [
        {
            "id": "nvimCorePid",
            "type": "promptString",
            "description": "Nvim 核心 PID（在 Nvim 中执行 :echo getpid() 获取）"
        },
        {
            "id": "nvimExCmd",
            "type": "promptString",
            "description": "启动后要单步跟踪执行的 Ex 命令（无需前缀冒号）",
            "default": "help multicursor"
        }
    ]
}
```

### 5.2 `.vscode/tasks.json`

配套提供默认增量编译（`Cmd+Shift+B`）、调试前清理残留 `/tmp/nvim-debug.sock`、一键启动 `--remote-ui` 交互终端、跑指定功能测试及刷新 `clice` 索引任务：

```json
{
    "version": "2.0.0",
    "tasks": [
        {
            "label": "build: Neovim (Debug 增量编译)",
            "type": "shell",
            "command": "/opt/homebrew/bin/cmake",
            "args": [
                "--build",
                "build"
            ],
            "options": {
                "cwd": "${workspaceFolder}"
            },
            "group": {
                "kind": "build",
                "isDefault": true
            },
            "problemMatcher": [
                "$gcc"
            ]
        },
        {
            "label": "debug: 准备调试环境（清 socket + 增量编译）",
            "type": "shell",
            "command": "rm -f /tmp/nvim-debug.sock && /opt/homebrew/bin/cmake --build build",
            "options": {
                "cwd": "${workspaceFolder}"
            },
            "problemMatcher": [
                "$gcc"
            ]
        },
        {
            "label": "ui: 连接调试中的 Headless Nvim (--remote-ui)",
            "type": "shell",
            "command": "${workspaceFolder}/build/bin/nvim",
            "args": [
                "--server",
                "/tmp/nvim-debug.sock",
                "--remote-ui"
            ],
            "options": {
                "cwd": "${workspaceFolder}"
            },
            "presentation": {
                "echo": true,
                "reveal": "always",
                "focus": true,
                "panel": "dedicated"
            },
            "problemMatcher": []
        },
        {
            "label": "run: 启动本地 Debug Nvim (--clean 纯原生)",
            "type": "shell",
            "command": "${workspaceFolder}/build/bin/nvim",
            "args": [
                "--clean",
                "--luamod-dev",
                "--cmd",
                "set rtp+=${workspaceFolder}/build/runtime"
            ],
            "options": {
                "cwd": "${workspaceFolder}",
                "env": {
                    "VIMRUNTIME": "${workspaceFolder}/runtime"
                }
            },
            "presentation": {
                "echo": true,
                "reveal": "always",
                "focus": true,
                "panel": "dedicated"
            },
            "problemMatcher": []
        },
        {
            "label": "test: 运行指定功能测试 (functionaltest)",
            "type": "shell",
            "command": "make",
            "args": [
                "functionaltest",
                "TEST_FILE=${input:testFile}"
            ],
            "options": {
                "cwd": "${workspaceFolder}"
            },
            "group": "test",
            "problemMatcher": []
        },
        {
            "label": "clice: 预构建离线索引 (clice index)",
            "type": "shell",
            "command": "$HOME/local/bin/clice",
            "args": [
                "index"
            ],
            "options": {
                "cwd": "${workspaceFolder}"
            },
            "problemMatcher": []
        }
    ],
    "inputs": [
        {
            "id": "testFile",
            "type": "promptString",
            "description": "要运行的功能测试文件相对路径",
            "default": "test/functional/example_spec.lua"
        }
    ]
}
```

### 5.3 三种常用断点调试姿势

1. **姿势一（主力推荐）：Headless 启动 + `--remote-ui` 交互触发**
   - 在目标源码（如 `src/nvim/main.c` 启动链路或 `src/nvim/normal.c` 的 `normal_execute`）打好断点；
   - 运行与调试面板选择 **`(CodeLLDB) Launch Nvim 核心 (--headless --clean，可断 main 启动链)`**（想测个人配置选第二项），按 **`F5`**；
   - 若断点设在交互按键上：按 `Cmd+Shift+P` → `Tasks: Run Task` → 选择 **`ui: 连接调试中的 Headless Nvim (--remote-ui)`**，在弹出的集成终端里敲击按键即可精确命中断点。
2. **姿势二：单条 Ex 命令快进单步**
   - 只想追踪某条冒号命令（如 `:help multicursor`、`:set diffopt=...`）的 C 执行路径时，打好断点后选择 **`(CodeLLDB) Launch 单步执行单条 Ex 命令后退出 (+cmd)`** 按 **`F5`**，输入命令回车即可，无需启动 UI 客户端。
3. **姿势三：Attach 外部已打开的本地 Nvim 现场**
   - 在外部终端已打开的 `build/bin/nvim` 中执行 `:echo getpid()` 记下 Server 核心进程号（**不要选外层 TUI 进程 PID**）；
   - 选择 **`(CodeLLDB) Attach Nvim 核心（输入 PID）`** 按 **`F5`** 填入该 PID 即可挂载。

---

## 6. 测试验证常用命令

```sh
# 在仓库根目录执行
# 运行单个功能测试文件（推荐改码后最快验证手段）
make functionaltest TEST_FILE=test/functional/example_spec.lua

# 按用例名关键字过滤运行（通过 BUSTED_ARGS 传 -t）
make functionaltest TEST_FILE=test/functional/example_spec.lua BUSTED_ARGS="-t 'screen test'"
```
