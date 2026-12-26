# Neovim 0.13 全面学习与源码研究总览

> - **主仓库（源码与学习文档合一）**：当前仓库（`origin`: `Ruomenger/neovim` 的 `study` 分支，跟踪 `upstream/release-0.13`）
> - **日常个人配置仓库**：`$HOME/.config/nvim`（`origin`: `Ruomenger/nvimdots`，基于 `ayamir/nvimdots`，个性化定制仅写 `lua/user/`）
> - **主力工具流**：**Neovim**（`~/.config/nvim`，日常编码 / `:help` / 全局检索 / `--luamod-dev` 热改内置 Lua） + **VS Code**（`clice` + `CodeLLDB`，C 结构体内存透视 / 生成头文件上下文跳转 / 可视化断点单步）
> - **核心定位**：将 **「80% 体系化使用与个人配置掌控」** 与 **「20% 按需源码查证与调试实验」** 统一收敛在本 `study/` 目录中集中维护，直接紧贴一手源码树，不再跨目录分散记录。

---

## 1. `study/` 目录文档全景导航

本目录下的文档按 **「体系化学习章节（`01`~`10`）」** 与 **「源码研究与调试专项底座（4 篇案头手册）」** 两条互相咬合的线索组织：

### 1.1 总览与体系化学习章节（80% 主线）

| 文档 | 定位与核心内容 | 当前状态 |
|---|---|---|
| [`README.md`](./README.md)（本文） | **全局总入口**：学习目标、双仓库协作约定、四级查证闭环、`01`~`10` 章完整大纲与源码/测试映射总表、章节写作模板 | 持续维护 |
| [`AGENTS.md`](./AGENTS.md) | **个人分支 AI 规则真源**：`study` 分支提交与路径脱敏红线、Debug 启动与测试命令、章节写作规范（根目录通过本地忽略的 `AGENTS.override.md` 与 `GEMINI.md` 软链接接入 Codex / Gemini） | 持续维护 |
| [`01-帮助系统自查工具与0.13环境基线.md`](./01-帮助系统自查工具与0.13环境基线.md) | `:help` 标签前缀规约与 `gO`/`g==`、`nvim --clean` 二分隔离、排障四件套（`:verbose`/`:Inspect`/`:checkhealth`/`:log`）、0.13 默认基线与 `~/.config/nvim` 7 处差异对照 | 已完成 |
| `02` ~ `10` 章专题文档 | 模态编辑与多光标 → 寄存器/宏/Undo → Buffer/Window/终端 → 搜索/Quickfix → 折叠/Diff → Lua 运行时与配置 → Treesitter → 内置 LSP → 异步扩展实战（详纲见 [§4.1](#41-章节路线大纲与学习进度)） | 待按序推进 |

### 1.2 源码研究与调试专项手册（20% 案头底座，随主线按需查阅实操）

| 文档 | 定位与解决的问题 | 建议阅读时机 |
|---|---|---|
| [`源码研究起步与双工具工作流.md`](./源码研究起步与双工具工作流.md) | **源码入门导览**：新手看源码的三条铁律、Neovim & VS Code 双编辑器分工矩阵与协同贴士、从 0 到 1 的五阶段（Stage 0~4）源码渐进路线 | 准备第一次翻阅或调试仓库源码时通读（10 分钟） |
| [`编译与VSCode调试配置.md`](./编译与VSCode调试配置.md) | **环境底座手册**：macOS Debug 编译、`VIMRUNTIME`/`E433` 与 TUI/Server 双进程两个必踩大坑、`.clice` + `CodeLLDB` 5 套调试配置备份 | 首次配环境、`make distclean` 重建或忘记怎么挂核心进程断点时查 |
| [`源码地图与命名惯例速查.md`](./源码地图与命名惯例速查.md) | **案头防迷路字典**：顶层与 `runtime/lua/` 四层职责、`src/gen/` → `build/*.generated.h` 生成体系、核心结构体（`buf_T`/`win_T`/`MarkTree`）、Vim C 黑话表与读码红黑榜 | 遇到“`.h` 怎么是空的 / `rg` 搜不到入口 / `nv_` `ml_` `eap` 是啥”时随时翻 |
| [`新手实战-五条核心链路追踪手册.md`](./新手实战-五条核心链路追踪手册.md) | **手把手断点实验手册**：精选 5 条代表性链路（内置 Lua 热改 → `options.lua` 查表 → `main.c` 双进程与 `:help` → Normal `dw` 状态机 → Extmark 与 0.13 多光标 `CmdAtom`） | 推进 `01`~`06` 章期间每次抽 20~40 分钟跑通一条，亲手打通任督二脉 |

---

## 2. 读者画像、核心目标与双仓库协作约定

### 2.1 背景与要解决的三大痛点

- **已有经验与环境**：长期使用 Vim，熟悉基础模态移动与常用编辑操作，但高级特性偏碎片化；现已全面转向 **Neovim 0.13**（日常运行 `NVIM v0.13.0`，仓库内另备有 `Build type: Debug` 本地构建二进制），个人配置基于 `ayamir/nvimdots`（纯 Lua + `lazy.nvim`）。
- **核心痛点**：
  1. **核心编辑能力不成体系**：对操作符、动作、文本对象、寄存器、宏、跳转栈、全局批处理、Quickfix、折叠、Diff 等机制缺少统一的组合心智模型，复杂编辑易退回重复按键或临时上网搜命令。
  2. **原生机制与配置套件边界模糊**：直接基于 `nvimdots` 开发，容易分不清某个行为/按键究竟来自 Neovim 0.13 原生默认、内置 `runtime/lua/` 标准库，还是 `lazy.nvim` 管理的第三方插件；在 `lua/user/` 定制或排障时缺少系统抓手。
  3. **疑惑与排障缺少一手查证闭环**：网上的 Vim/Neovim 资料版本跨度极大（混杂老旧 Vimscript 写法与 0.8~0.10 过时 Lua API），需要一套从内置 `:help` 一路直达本仓源码真源的求证方法。

### 2.2 四大核心学习目标

整体遵循 **「全面掌握使用与定制为主（80%），按需查证底层实现为辅（20%）」** 的主次定位——不脱离实际编辑需求生啃全部 C 源码，而是让源码成为理解使用与排障的底气：

1. **把模态编辑能力补齐成体系**：建立“语法组合式编辑”直觉（`次数 + 操作符 + 文本对象/动作`），系统打通寄存器、宏、标记与跳转表、正则与跨文件批处理、0.13 原生多光标、窗口/Buffer/Tabpage、Quickfix、折叠与 Diff。
2. **厘清 Neovim 0.13 原生基线与插件边界**：以 **Neovim 0.13** 为统一基线，搞清现代 Neovim 原生已内置的能力（LSP、Treesitter、Diagnostic、多光标、重构后的 `cmdwin`、`vim.system`/`vim.async` 等），以及 `~/.config/nvim` 各插件在原生之上各自补足了什么。
3. **完全掌控个人配置（`~/.config/nvim`）与独立排障**：吃透启动加载链、`runtimepath`、核心 Lua 接口与 `nvimdots` 的 `lua/user/` 覆盖合并机制；熟练运用 `:help`、`:verbose`、`:Inspect`、`:checkhealth`、`:Lazy` 独立定位问题。
4. **具备按需下钻源码的查证能力**：对某个功能“为什么这么工作”产生好奇或 `:help` 未讲透边界条件时，能直接在当前仓库的 `runtime/doc/`、`runtime/lua/vim/` 乃至 `src/nvim/` 中定位实现并断点验证。

### 2.3 双仓库协作约定

| 仓库路径 | 角色定位 | 使用与维护约定 |
|---|---|---|
| 当前仓库（`neovim/`） | **源码参考、调试沙箱与学习总结主仓库**（`origin`: `Ruomenger/neovim`，`upstream`: `neovim/neovim`，当前分支 `study` 跟踪 `release-0.13`） | 本地最权威的一手文档库、内置 Lua 标准库真源与断点调试环境。所有体系化学习章节（`01`~`10`）与源码研究手册统一沉淀在仓库 [`study/`](./) 目录下，日常笔记演进与源码实验在 `study` 分支提交并推送到个人 `origin`。 |
| `$HOME/.config/nvim` | **个人日常配置仓库**（`origin`: `Ruomenger/nvimdots`，`github`: `ayamir/nvimdots`） | 日常主力开发环境。严格遵循该仓 `AGENTS.md`：个性化配置与实验只改 `lua/user/`（已被 `.gitignore` 忽略），不随意改动 `lua/core/`、`lua/modules/`、`lua/keymap/` 公共层。学习时常配合 `nvim --clean` 做纯原生对照验证。 |

---

## 3. 从现象到源码的四级下钻查证路径

遇到“这个功能到底怎么工作的 / 为什么我的配置表现不对”时，按从轻到重的顺序查证，绝大多数问题在前三级即可解决：

1. **第一级：内置自查与一手文档**
   - 查文档：`:help <主题>` / `:helpgrep <关键词>`（对照本仓 `runtime/doc/*.txt`，0.13 变更总览看 `runtime/doc/news.txt`，与 Vim 差异看 `runtime/doc/vim_diff.txt`）。
   - 查来源：`:verbose map <lhs>`（看映射由哪个文件哪一行设置）、`:verbose set <opt>?`（看选项最后由谁修改）、`:Inspect`（看光标下的 Treesitter 语法节点、LSP 语义高亮与 Extmark）、`:checkhealth`。
2. **第二级：个人配置层（`~/.config/nvim`）**
   - 按启动链 `init.lua -> lua/core/init.lua -> options / event / pack -> keymap` 检索；确认插件懒加载时机（`:Lazy`）以及 `lua/user/` 下的递归合并语义（如列表追加 vs 覆盖）。
3. **第三级：Neovim 内置运行时与 Lua 标准库（本仓 `runtime/`）**
   - 现代 Neovim 大量高级能力由**纯 Lua** 实现，可读性极高（配合 `--luamod-dev` 修改免重编即时生效，实验步骤见 [`新手实战-五条核心链路追踪手册.md`](./新手实战-五条核心链路追踪手册.md) 链路一）：
     - 内置默认行为与核心桥接：`runtime/lua/vim/_core/defaults.lua`、`editor.lua`、`system.lua`、`help.lua`、`mcursor.lua`
     - 标准库模块：`runtime/lua/vim/keymap.lua`、`fs.lua`、`hl.lua`、`async.lua`、`filetype.lua`、`_inspector.lua`
     - 内置 IDE 三大件：`runtime/lua/vim/lsp/`、`runtime/lua/vim/treesitter/`、`runtime/lua/vim/diagnostic.lua`
4. **第四级：声明式元数据真源表与 C 核心（本仓 `src/nvim/`）**
   - 架构与规范总览先看 `runtime/doc/dev_arch.txt`、`runtime/doc/dev_tools.txt` 及 [`源码地图与命名惯例速查.md`](./源码地图与命名惯例速查.md)。
   - 先查**声明式 Lua 真源表**（构建期经 `src/gen/*.lua` 生成 `build/` 下的 C 分发表与 `*.generated.h`）：
     - 选项定义与默认值：`src/nvim/options.lua`
     - Ex 冒号命令定义：`src/nvim/ex_cmds.lua`
     - 内置 Vimscript 函数表：`src/nvim/eval.lua`
     - 自动命令事件与 `v:` 变量表：`src/nvim/auevents.lua`、`src/nvim/vvars.lua`
   - 再用 VS Code `clice` + `CodeLLDB`（配置见 [`编译与VSCode调试配置.md`](./编译与VSCode调试配置.md)）定点查看或断点单步核心 C 模块：`src/nvim/api/*.c`、`state.c`、`normal.c`、`ops.c`、`ex_docmd.c`、`buffer.c`/`memline.c`、`extmark.c`/`marktree.c`、`event/`。

---

## 4. 学习路线、进度与源码映射

路线按 **「先打通高频编辑内功 → 再掌握多文件工程工作流 → 接着吃透 Lua 配置与现代 IDE 三大件（Treesitter / LSP / Diagnostic） → 最后完成异步扩展开发与综合调试实战」** 递进编排。推进过程中可同步按 [`源码研究起步与双工具工作流.md`](./源码研究起步与双工具工作流.md) 的 Stage 0~4 穿插完成源码小实验。

### 4.1 章节路线大纲与学习进度

- [x] [`01-帮助系统自查工具与0.13环境基线.md`](./01-帮助系统自查工具与0.13环境基线.md)
  高效检索 `:help` 的标签规律（`i_` / `v_` / `c_` / `o_` / `'option'` / `:cmd` / `CTRL-*`）；`nvim --clean` 与 `~/.config/nvim` 双环境对照实验法；排障四件套（`:verbose`、`:Inspect`、`:checkhealth`、`:messages`/`:log`）；Neovim 0.13 核心新特性与行为基线速览
  *按需看实现*：`runtime/doc/` 组织与构建期 `helptags` 生成机制；Neovim 启动初始化主链路（`src/nvim/main.c` 到 `runtime/` 加载顺序）
- [ ] `02-模态编辑语法体系-操作符动作文本对象与多光标.md`
  模态状态转换心智（Normal / Operator-Pending / Visual 字符·行·块 / Insert / Cmdline）；`[count] + operator + [count] + motion/text-object` 正交组合语法（含 0.13 新增 `il`/`al` 文本对象）；`.` 点命令重复机制（含 0.13 Insert 全会话重放与语义化 Visual 重复）；**0.13 原生多光标（`multicursor`：`Q` / `zq` / `q=` / `gQ` / `<C-l>`）**；对照 `nvimdots` 中的移动与编辑增强插件
  *按需看实现*：`src/nvim/normal.c`（`nv_cmds` 分发表与 Operator-Pending 状态流转）、`src/nvim/ops.c`、0.13 `multicursor` 核心实现锚点（`src/nvim/input_cmdatom.c`、`src/nvim/mcursor.c` 与 `runtime/lua/vim/_core/mcursor.lua`）
- [ ] `03-寄存器宏跳转栈与持久化撤销体系.md`
  九类寄存器完整版图（无名 `""`、拷贝专用 `"0`、删除栈 `"1`-`"9`、具名与追加 `"a`/`"A`、黑洞 `"_`、系统剪贴板 `"+`、表达式 `"=`、只读寄存器）及 `CTRL-R` 跨模式插入；宏录制、编辑修正、递归/批量执行与防踩坑；局部/全局 Marks（含 `:marks` 查看 extmark）、Jumps（`<C-o>`/`<C-i>`）、Changes（`g;`/`g,`）与持久化 Undo 树
  *按需看实现*：`~/.config/nvim/lua/core/init.lua` 的 macOS `pbcopy`/`pbpaste` 剪贴板 Provider 机制（`runtime/autoload/provider/clipboard.vim`）、`src/nvim/register.c`、`mark.c` 与 `undo.c`
- [ ] `04-缓冲区窗口标签页与终端会话工作流.md`
  彻底厘清 **Buffer（内存文档） vs Window（视口） vs Tabpage（视口布局工作区）** 三层正交模型；分屏布局、窗口跳转/尺寸调整与四级工作目录作用域（`:cd` / `:tcd` / `:lcd` / 0.13 `:bcd`）；特殊窗口：内置 `:terminal`、0.13 重构为普通窗口的命令行窗口 `cmdwin`（`q:` / `q/`，支持 `'inccommand'`）、`:restart`（`ZR`）会话保持重启；对照 `~/.config/nvim` 中的 bufferline、`nvim-tree`（软链接目录处理）与项目管理
  *按需看实现*：`buf_T` / `win_T` / `tabpage_T` 核心数据结构关系（`runtime/doc/dev_arch.txt`、`src/nvim/buffer_defs.h`）、浮窗机制 `src/nvim/winfloat.c`
- [ ] `05-搜索替换Quickfix与跨文件重构批处理.md`
  Vim 正则实战精要（`\v` very magic、分组引用、`\zs`/`\ze` 精确裁剪匹配边界）与 `'inccommand'` 实时替换预览；`:substitute` 常用标志与 `gn`/`cgn` 渐进式重构；`:global` / `:vglobal` 结构化行批处理；**Quickfix 与 Location List 核心工作流**（`:vimgrep` / `rg` 灌入 + `:cdo` / `:cfdo` 跨文件批量改盘）；打通 `~/.config/nvim` 中 Telescope（`<leader>ff` / `<leader>fp` → 推入 Quickfix 批处理）的工程闭环
  *按需看实现*：`'inccommand'` 预览缓冲区机制、`src/nvim/quickfix.c`，并复盘 `lua/user/configs/telescope.lua` 中 `rg --files`、`.ignore` 与软链接 `follow = true` 的协作逻辑
- [ ] `06-折叠Diff模式与阅读大型源码库技巧.md`
  折叠机制与日常操作（`za`/`zA`/`zR`/`zM`/`zv`/`zj`/`zk`，`foldmethod` 从 `manual`/`indent` 到 Treesitter/LSP `expr` 折叠）；**内置 Diff 深度实战**（`nvim -d` / `:diffthis`、`[c`/`]c`、`do`/`dp` 及 0.13 点重复支持，结合 `lua/user/options.lua` 已配置的 `inline:word,linematch:60,algorithm:patience` 逐项拆解 `diffopt` 效果）；高效阅码辅助（`zz`/`zt`/`zb`、`gf` 含 0.13 `file://` 支持、空白符可视化与大文件性能取舍）
  *按需看实现*：内置 xdiff 集成与 `linematch` 行对齐算法（`src/nvim/diff.c`）、折叠树计算 `src/nvim/fold.c`
- [ ] `07-Neovim运行时机制与个人Lua配置体系掌控.md`
  `runtimepath` 与 `packpath` 标准目录职责（`plugin/`、`ftdetect/`、`ftplugin/`、`after/`、`autoload/`、`lua/`）及文件类型识别流程；Neovim Lua 核心接口选型与惯用法（`vim.o`/`vim.bo`/`vim.wo` vs `vim.opt`、`vim.g`/`vim.b`、`vim.keymap.set`、`nvim_create_autocmd`、`nvim_create_user_command`、`vim.fn` vs `vim.api`）；全面拆解 `~/.config/nvim` 的启动链、`lazy.nvim` 懒加载触发机制、`lua/user/` 递归合并规则及现有个人模块（`dark-mode.lua`、`input-method.lua`）
  *按需看实现*：`runtime/lua/vim/_init_packages.lua`、`runtime/lua/vim/_core/editor.lua`、`runtime/lua/vim/keymap.lua`、`src/nvim/options.lua` 与 `src/nvim/lua/executor.c`
- [ ] `08-Treesitter语法树理解与结构化编辑.md`
  传统正则语法高亮 vs Treesitter 增量具体语法树（CST）；四大实用能力：高精度高亮、语法折叠与缩进、**AST 级文本对象与节点跳转/参数交换**（函数、类、参数、条件/循环块）、长函数顶部上下文提示；用 `:Inspect` / `:InspectTree` 实时观察语法树并动手微调一条 Query（`highlights.scm` / `injections.scm` / `textobjects.scm`）；梳理 `~/.config/nvim` 中的 Treesitter 配置与解析器管理
  *按需看实现*：`runtime/lua/vim/treesitter/`（`highlighter.lua`、`query.lua`、`_fold.lua`）、`runtime/queries/`，以及支撑虚拟文本/高亮叠加的底层基石 **Extmark**（`src/nvim/extmark.c`、`marktree.c`）
- [ ] `09-内置LSP诊断补全与现代IDE开发闭环.md`
  Neovim 内置 LSP 客户端工作模型（Server 启动与复用、`root_dir` 识别、`LspAttach` 动态绑定、Client/Server Capability 协商）；0.11~0.13 原生 `vim.lsp.config` / `vim.lsp.enable` 精简配置模型 vs `nvimdots` 当前 LSP / Mason / Formatter / Linter 组装方式对照；代码导航、语义重命名、Code Action、Inlay Hints、**`vim.diagnostic` 诊断配置与跳转**、补全/Snippet 协同及 DAP 调试入门
  *按需看实现*：`runtime/lua/vim/lsp/`（`client.lua`、`rpc.lua`、`buf.lua`、`completion.lua`）与 `runtime/lua/vim/diagnostic.lua`
- [ ] `10-异步扩展定制与Neovim源码综合调试实战.md`
  用几十行 Lua 给自己在 `lua/user/` 写实用小工具（浮动窗口/快捷面板、基于 `vim.system` / `vim.uv` / 0.13 `vim.async` 的非阻塞外部工具调用，搞懂事件循环、`vim.schedule` 与 `api-fast` 限制）；依托本仓已配好的 Debug 构建与 `clice` + `CodeLLDB` 环境，综合走通“定制或改造一个核心/Lua 特性 → 断点单步观察事件循环队列 → 编写并运行 `test/functional/` 用例验证”的完整工程闭环
  *按需看实现*：`runtime/doc/dev_arch.txt`、`runtime/doc/dev_tools.txt`、`runtime/lua/vim/_core/system.lua`、`src/nvim/event/`（libuv 事件循环封装）与构建期代码生成器 `src/gen/`

### 4.2 各章节按需下钻源码与功能测试速查表

推进每一章的使用学习时，若想做“20% 按需看实现”，直接按下表在本仓库内对号入座：

| 学习章节 | 优先读的 Lua / 文档（第 1~2 层） | 按需下钻的 C 核心模块（第 3~4 层） | 对应功能测试参考（`test/functional/`） |
|---|---|---|---|
| **[01 帮助系统与 0.13 基线](./01-帮助系统自查工具与0.13环境基线.md)** | `runtime/ftplugin/help.lua`<br>`runtime/lua/vim/_core/{defaults,help}.lua`<br>`runtime/lua/vim/_inspector.lua` | `src/gen/gen_helptags.lua`<br>`src/nvim/main.c`（启动顺序）<br>`src/nvim/help.c`（`ex_help`） | `editor/defaults_spec.lua`<br>`ex_cmds/help_spec.lua` |
| **02 模态编辑语法与 0.13 多光标** | `runtime/doc/dev_arch.txt`（`*dev-multicursor*`）<br>`runtime/lua/vim/_core/mcursor.lua` | `src/nvim/normal.c`（`nv_cmds`、`nv_operator`）<br>`src/nvim/ops.c`（`do_pending_operator`）<br>`src/nvim/textobject.c`<br>`src/nvim/{input_cmdatom,mcursor}.c` | `editor/mode_normal_spec.lua`<br>`editor/operator_spec.lua`<br>`editor/textobject_spec.lua`<br>`editor/mcursor_spec.lua` |
| **03 寄存器、宏、跳转栈与 Undo** | `runtime/autoload/provider/clipboard.vim`<br>`runtime/lua/vim/_core/marks.lua` | `src/nvim/register.c`<br>`src/nvim/mark.c`<br>`src/nvim/undo.c`<br>`src/nvim/shada.c` | `editor/put_spec.lua`<br>`editor/macro_spec.lua`<br>`editor/mark_spec.lua`<br>`editor/undo_spec.lua` |
| **04 Buffer / Window / Tabpage / 终端** | `runtime/lua/vim/_core/cmdwin.lua`<br>`runtime/lua/vim/_core/server.lua` | `src/nvim/buffer_defs.h`（`buf_T`/`win_T`/`tabpage_T`）<br>`src/nvim/{buffer,window,winfloat,memline}.c`<br>`src/nvim/terminal.c` | `editor/tabpage_spec.lua`<br>`editor/cmdwin_spec.lua`<br>`api/window_spec.lua`<br>`terminal/` |
| **05 搜索替换、Quickfix 与批处理** | `src/nvim/ex_cmds.lua`（`substitute`/`global`/`cdo`） | `src/nvim/search.c`<br>`src/nvim/ex_cmds.c`（`ex_substitute` + `inccommand` 预览）<br>`src/nvim/quickfix.c` | `editor/search_spec.lua`<br>`legacy/substitute_spec.lua`<br>`ex_cmds/quickfix_commands_spec.lua` |
| **06 折叠、内置 Diff 与阅码** | `src/nvim/options.lua`（`diffopt` / `foldmethod`）<br>`runtime/lua/vim/treesitter/_fold.lua` | `src/nvim/diff.c`（内置 xdiff 与 `linematch` 算法）<br>`src/nvim/lua/xdiff.c`<br>`src/nvim/fold.c` | `ui/diff_spec.lua`<br>`lua/xdiff_spec.lua`<br>`editor/fold_spec.lua` |
| **07 运行时机制与 Lua 接口体系** | `runtime/lua/vim/_init_packages.lua`<br>`runtime/lua/vim/_core/{editor,options}.lua`<br>`runtime/lua/vim/{filetype,keymap,loader}.lua` | `src/nvim/runtime.c`<br>`src/nvim/lua/{executor,converter}.c`<br>`src/nvim/api/{vim,options,autocmd,command}.c` | `lua/option_and_var_spec.lua`<br>`lua/filetype_spec.lua`<br>`editor/runtime_spec.lua` |
| **08 Treesitter 语法树与 Extmark** | `runtime/lua/vim/treesitter.lua`<br>`runtime/lua/vim/treesitter/{highlighter,query,languagetree}.lua`<br>`runtime/queries/` | `src/nvim/lua/treesitter.c`<br>`src/nvim/{extmark,marktree,decoration,drawline}.c`<br>`src/nvim/api/extmark.c` | `treesitter/`<br>`api/extmark_spec.lua`<br>`ui/decorations_spec.lua` |
| **09 内置 LSP、诊断与补全** | `runtime/lua/vim/lsp.lua`<br>`runtime/lua/vim/lsp/{client,rpc,buf,completion,inlay_hint,semantic_tokens}.lua`<br>`runtime/lua/vim/diagnostic.lua` | 几乎 **95% 纯 Lua 实现**（底层仅复用 `vim.uv` 管道、Extmark 装饰与 `ins_compl` 补全接口 `src/nvim/insexpand.c`） | `plugin/lsp_spec.lua`<br>`lua/diagnostic_spec.lua` |
| **10 异步扩展与综合调试实战** | `runtime/lua/vim/_core/system.lua`<br>`runtime/lua/vim/async.lua`<br>`runtime/doc/{dev_arch,dev_tools}.txt` | `src/nvim/event/{loop,multiqueue,process,rstream,wstream}.c`<br>`src/gen/*.lua` | `lua/system_spec.lua`<br>`lua/async_spec.lua` |

---

## 5. 单篇章节写作规范与实践原则

### 5.1 单篇专题五段式结构

后续每推进一章（在 `study/` 下新增 `02-...md` ~ `10-...md`），统一按以下五部分组织文档，确保“学完就能用、配置看得懂、底层查得到”：

1. **核心心智模型与痛点场景**：这项机制解决什么实际编辑/开发问题；纠正以前碎片化用 Vim 时的常见误解，给出清晰的一句话心智模型。
2. **体系化用法与高频组合（0.13 基线）**：提炼正交规律与高频组合（不堆砌冷门命令词典），标注 Neovim 0.13 值得直接用起来的现代改进。
3. **原生基线 vs 个人配置（`~/.config/nvim`）对照**：对比 `nvim --clean` 纯原生表现与当前 `nvimdots` + `lua/user/` 下的实际按键/插件封装；说明如需调整应落 `lua/user/` 的哪个文件。
4. **按需看实现（源码查证锚点）**：列出对应的 `:help` 精确标签，以及本仓库中的关键文件、表结构或核心函数，解释 1~2 个“知其所以然”的底层关键设计（可联动 [`新手实战-五条核心链路追踪手册.md`](./新手实战-五条核心链路追踪手册.md) 中的断点实验）。
5. **动手练习与掌握自检**：设计在当前源码仓库或测试文本上 5~10 分钟可完成的实操练习、常见排障命令与过关检查项。

### 5.2 学习方法与实践原则

- **使用驱动，克制下钻**：始终围绕“让日常写代码、读代码、改配置更顺手”展开；源码只在“好奇底层机制”或“遇到文档没说清的边界行为”时定点切入，优先读 `runtime/lua/vim/`，必要时再追 `src/nvim/*.c`。
- **双环境 30 秒对照法**：遇到任何不确定的行为，先用 `nvim --clean <file>` 对照一眼，立刻区分是 Neovim 0.13 原生逻辑还是 `~/.config/nvim` 插件层逻辑。
- **每次只固化 3~5 个肌肉记忆**：每学完一章，挑出收益最高的 3~5 个操作融入当周日常开发，形成本能后再开下一章，避免贪多遗忘。
