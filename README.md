# Cogine

**A command and automation framework for World of Warcraft add-ons.**

[![CI](https://github.com/garrett-he/Cogine/actions/workflows/ci.yml/badge.svg)](https://github.com/garrett-he/Cogine/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)
[![Lua 5.1](https://img.shields.io/badge/Lua-5.1-2C2D72.svg)](https://www.lua.org/manual/5.1/)
[![Interface](https://badgen.net/badge/Interface/WoW/orange)](./Cogine.toc)

English · [简体中文](./README_zhCN.md)

Cogine is a command and automation framework for World of Warcraft add-ons.
It provides a small set of global `Cogine_*` Lua APIs for extension add-ons
rather than a standalone feature module: string commands with key-value
arguments, conditional execution, game-event queues, an internal event bus,
leveled colored logging and per-character configuration storage.

- **Interface IDs** (declared in `Cogine.toc`): `120107`, `50504`, `20506`,
  `11509`, `16001`.
- **Saved variable**: `CogineConfig` (per character, via
  `SavedVariablesPerCharacter`).
- **Runtime**: Lua 5.1, WoW client APIs only, no third-party runtime libraries.
- **License**: MIT (see [LICENSE](LICENSE)).

## Installation

Copy or symlink the repository folder into your WoW AddOns directory as
`Cogine` so the path ends with `Interface/AddOns/Cogine/Cogine.toc`, then
restart or run `/reload` in game.

```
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

Release packages produced with `.pkgmeta` exclude `spec/`, `docs/` and
development files automatically.

## Quick start

### Slash commands

Use `/cogine` in chat (empty input prints `help`):

```text
/cogine help
/cogine config
/cogine config set key=logLevel value=4
/cogine config get key=logLevel
```

`help` lists `Cogine version: <version>` and all registered commands sorted by
name. `config` lists `config` subcommands; `config get` and `config set`
read and write values in `CogineConfig`.

### Using Cogine from an extension add-on

Declare Cogine as a dependency in your add-on's `.toc` file so its globals
exist before your files run:

```text
## Dependencies: Cogine
```

Then register commands and run them through Cogine:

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

## Public API overview

- **Commands**: `Cogine_RegisterCommand`, `Cogine_UnregisterCommand`,
  `Cogine_GetAllRegisteredCommands`, `Cogine_ExecuteString`.
- **Events**: `Cogine_RegisterEvent`, `Cogine_UnregisterEvent`,
  `Cogine_RaiseEvent`.
- **Config**: `Cogine_GetConfig`, `Cogine_SetConfig`.
- **Errors**: `Cogine_GetLastError`, `Cogine_SetLastError`.
- **Logging**: `Cogine_CreateLogger`, `Cogine_GetDefaultLogger`,
  `Cogine_SetDefaultLogger`, `Cogine_PrintError`, `Cogine_PrintWarning`,
  `Cogine_PrintInfo`, `Cogine_PrintDebug`.

Built-in framework events:

- `COGINE_ERROR(text, ...)` logs errors and records `Cogine_GetLastError()`.
- `COGINE_COMMAND_EXECUTE(command, args, spec, ...)` runs before a handler
  (where `args["if"]` is evaluated); a listener returning `false` vetoes the run.

For the full syntax and behavior reference, see [docs/API.md](docs/API.md).

## Project layout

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

## Development

### Requirements

- **Lua 5.1** (required — newer Lua versions such as 5.5 are not supported by
  the current `luacheck` setup and are not the WoW runtime).
- `luacheck` and `busted` (install with `luarocks install luacheck busted`).
- [`just`](https://github.com/casey/just) for running tasks.
- `wowpack` (optional, only for `just build` release packaging).

If your default `lua` is a newer version, switch both Lua and LuaRocks to
5.1 first — for example with [`luaver`](https://github.com/dhavalkapil/luaver):

```sh
luaver use 5.1.5
luaver use-luarocks 3.11.1
```

### Tasks

| Command      | What it does                              |
| ------------ | ----------------------------------------- |
| `just lint`  | Runs `luacheck lib etc main.lua spec`     |
| `just test`  | Runs the Busted suite (`spec/*_spec.lua`) |
| `just check` | Runs lint and tests together              |
| `just build` | Packages the add-on with `wowpack`        |

Every push and pull request to `main` runs CI (`.github/workflows/ci.yml`)
with Lua 5.1, `luacheck` and `busted`.
