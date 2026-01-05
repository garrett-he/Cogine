# Cogine

**面向《魔兽世界》插件的命令与自动化框架。**

[![CI](https://github.com/garrett-he/Cogine/actions/workflows/ci.yml/badge.svg)](https://github.com/garrett-he/Cogine/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)
[![Lua 5.1](https://img.shields.io/badge/Lua-5.1-2C2D72.svg)](https://www.lua.org/manual/5.1/)
[![Interface](https://badgen.net/badge/Interface/WoW/orange)](./Cogine.toc)

[English](./README.md) · 简体中文

Cogine 是一个面向《魔兽世界》插件的命令与自动化框架。它本身不提供独立的功能模块，
而是向扩展插件提供一组精简的全局 `Cogine_*` Lua API：带键值参数的命令字符串、条件执行、
游戏事件队列、内部事件总线、分级彩色日志以及按角色保存的配置存储。

- **Interface 版本号**（声明在 `Cogine.toc` 中）：`120107`、`50504`、`20506`、
  `11509`、`16001`。
- **存档变量**：`CogineConfig`（通过 `SavedVariablesPerCharacter` 按角色保存）。
- **运行环境**：Lua 5.1，仅使用《魔兽世界》客户端 API，无第三方运行时依赖。
- **许可证**：MIT（见 [LICENSE](LICENSE)）。

## 安装

将仓库文件夹复制或软链接到《魔兽世界》的 AddOns 目录下，并将文件夹命名为 `Cogine`，
使插件清单路径以 `Interface/AddOns/Cogine/Cogine.toc` 结尾，然后重启游戏或在游戏内执行
`/reload`。

```text
World of Warcraft/
└── _retail_/
    └── Interface/
        └── AddOns/
            └── Cogine/
                ├── Cogine.toc
                ├── main.lua
                ├── lib/
                └── etc/
```

使用 `.pkgmeta` 打出的发布包会自动排除 `spec/`、`docs/` 以及开发工具配置文件。

## 快速上手

### 斜杠命令

在聊天框中输入 `/cogine`（空输入等同于执行 `help`）：

```text
/cogine help
/cogine config
/cogine config set key=logLevel value=4
/cogine config get key=logLevel
```

`help` 会打印 `Cogine version: <version>`，并按名称字典序列出所有已注册的命令。
`config` 列出 `config` 子命令；`config get` 和 `config set` 用于读写
`CogineConfig` 中的配置值。

### 在扩展插件中使用 Cogine

在你的插件 `.toc` 文件中声明依赖 Cogine，确保你的 Lua 文件运行时 Cogine 的全局函数
已经加载：

```text
## Dependencies: Cogine
```

随后即可注册命令并通过 Cogine 执行：

```lua
Cogine_RegisterCommand("greet", "Print a greeting", function(args)
    Cogine_PrintInfo("Hello, %s!", args.name or "traveler")
end)

-- Immediate execution: returns true on success, false on failure or veto.
Cogine_ExecuteString("greet name=Tester")

-- Conditional execution: quote expressions that contain spaces or quotes.
Cogine_ExecuteString([[greet name=Tester if='UnitName("player") == "Tester"']])

-- Event-driven execution: runs every time PLAYER_ENTERING_WORLD fires.
Cogine_ExecuteString("greet name=Login on=PLAYER_ENTERING_WORLD")
```

## 公开 API 概览

- **命令**：`Cogine_RegisterCommand`、`Cogine_UnregisterCommand`、
  `Cogine_GetAllRegisteredCommands`、`Cogine_ExecuteString`。
- **事件**：`Cogine_RegisterEvent`、`Cogine_UnregisterEvent`、`Cogine_RaiseEvent`。
- **配置**：`Cogine_GetConfig`、`Cogine_SetConfig`。
- **错误**：`Cogine_GetLastError`、`Cogine_SetLastError`。
- **日志**：`Cogine_CreateLogger`、`Cogine_GetDefaultLogger`、
  `Cogine_SetDefaultLogger`、`Cogine_PrintError`、`Cogine_PrintWarning`、
  `Cogine_PrintInfo`、`Cogine_PrintDebug`。

框架内置事件：

- `COGINE_ERROR(text, ...)`：通过默认 logger 输出错误日志，并记录为
  `Cogine_GetLastError()` 的返回值。
- `COGINE_COMMAND_EXECUTE(command, args, spec, ...)`：在 handler 执行前触发
  （内置监听器在此求值 `args["if"]`）；任一监听器返回 `false` 都会阻止本次执行。

完整的语法和行为参考请阅读 [docs/API.md](docs/API.md)（英文）。

## 项目结构

```text
Cogine.toc          Add-on manifest, load order and per-character SavedVariables
main.lua            Entry point: game-event listener, /cogine, logger bootstrap
lib/
  error.lua         Last-error storage (Cogine_GetLastError / SetLastError)
  config.lua        Per-character config wrapper around CogineConfig
  event.lua         Synchronous event bus with false-stop semantics
  logging.lua       Colored leveled loggers and default logger helpers
  expression.lua    Sandboxed AST expression parser/evaluator (no loadstring)
  command.lua       Command registry, key=value parser, if/on execution
etc/
  events.lua        Built-in COGINE_ERROR and COGINE_COMMAND_EXECUTE handlers
  commands.lua      Built-in help and config commands
spec/               Busted unit and end-to-end tests (loads files from Cogine.toc)
docs/API.md         Public API reference for extension authors
```

## 开发

### 环境依赖

- **Lua 5.1**（必需——当前 `luacheck` 配置不支持 5.5 等更新版本，且 5.1 才是游戏运行时）。
- `luacheck` 和 `busted`（通过 `luarocks install luacheck busted` 安装）。
- [`just`](https://github.com/casey/just)：用于运行任务。
- `wowpack`（可选，仅在执行 `just build` 发布打包时需要）。

如果本机默认 `lua` 是更新版本，请先将 Lua 和 LuaRocks 一并切换到 5.1，例如使用
[`luaver`](https://github.com/dhavalkapil/luaver)：

```sh
luaver use 5.1.5
luaver use-luarocks 3.11.1
```

### 常用任务

| 命令         | 作用                                    |
| ------------ | --------------------------------------- |
| `just lint`  | 运行 `luacheck lib etc main.lua spec`   |
| `just test`  | 运行 Busted 测试集（`spec/*_spec.lua`） |
| `just check` | 依次运行静态检查与测试                  |
| `just build` | 使用 `wowpack` 打包插件                 |

向 `main` 分支发起的每次 push 和 pull request 都会触发 CI
（`.github/workflows/ci.yml`），在 Lua 5.1 环境下运行 `luacheck` 和 `busted`。
