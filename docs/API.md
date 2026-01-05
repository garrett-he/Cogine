# Cogine API

Cogine is a command and automation framework add-on for World of Warcraft. It
ships no standalone user-facing feature modules; extension add-ons build on the
`Cogine_*` global functions below.

Extension add-ons should declare Cogine in their `.toc` file:

```text
## Dependencies: Cogine
```

All `Cogine_*` public functions are available once Cogine finishes loading.
Do not call them from an add-on that loads before Cogine without declaring the
dependency. Cogine targets Lua 5.1 and does not use `loadstring`.

## Command strings

Commands are registered by name, optionally containing spaces (for example
`config get`). `Cogine_ExecuteString(str, ...)` parses a command string:

1. Leading and trailing whitespace is stripped. An empty string raises
   `COGINE_ERROR` and returns `false` without throwing a Lua error.
2. The parser finds the longest registered command name that prefixes the
   remaining string, followed by the end of the string or whitespace. Parent
   namespaces such as `config` do not need to be registered themselves. Names
   are case-sensitive.
3. If no command matches, `COGINE_ERROR` is raised and `false` is returned.
4. Remaining text is parsed as `key=value` pairs in a single left-to-right pass.

### Argument keys and values

Keys consist of letters, digits and hyphens (`[%w%-]+`) immediately followed by
`=`. Values come in two forms:

- **Quoted strings**: enclosed in matching single `'...'` or double `"..."`
  quotes. Inner text (including spaces, `=` and the other quote character) is
  preserved verbatim as a string and never type-converted. Empty strings such as
  `key=""` are allowed. Escape sequences are not expanded. An unclosed quote or
  non-whitespace characters immediately after the closing quote abort the run
  with `COGINE_ERROR`.
- **Bare values**: run until the next whitespace character and cannot contain
  quotes or be empty. Bare values are converted automatically:
  - `true` becomes boolean `true`; `false` becomes boolean `false`.
  - `nil` becomes `nil` (which leaves `args.key` unset in Lua tables).
  - Integers (`^-?%d+$`) and decimals (`^-?%d+%.%d+$`, `^-?%.%d+$`) become
    numbers (for example `-7`, `3.14`, `-0.5`).
  - Anything else stays a string (for example `hello-world`).

Tokens without `key=value` structure abort the run with `COGINE_ERROR`. For
example, an expression containing spaces must be quoted:
`if='UnitName("player") == "Tester"'`.

### Reserved argument keys

Two keys are handled by the framework itself:

- `if=<expression>` runs the command only when the condition is truthy:
  - Missing (`nil`) runs the command.
  - A boolean value (`if=true` / `if=false`) is used directly (`false` vetoes).
  - A string expression is evaluated by the built-in expression engine. Errors
    and non-truthy results (`false` or `nil`; note Lua treats `0` as truthy)
    cancel execution. Errors also print a warning log.
  - Any other type (for example a bare numeric `if=123`) prints a warning log
    and vetoes execution.
  - `if` is evaluated through `COGINE_COMMAND_EXECUTE` right before the handler
    runs, not when arguments are first parsed.
- `on=<EVENT>` queues the command to run when the specified WoW game event
  fires instead of running it immediately:
  - `on` is removed from `args` before queueing. Invalid or non-string event
    names raise `COGINE_ERROR`.
  - Queueing is persistent for the session: every time the game event fires,
    all commands queued on it run in queue order (`/reload` clears queues).
  - Each fire passes through `COGINE_COMMAND_EXECUTE`, so `if` is evaluated at
    that moment, with access to globals or values valid at that time.
  - When triggered by a game event, the handler is called as
    `handler(args, event, ...)` where `event` is the game event name and the
    remaining arguments are the event payload.

When `on=` is omitted, `Cogine_ExecuteString(str, ...)` executes immediately and
forwards its extra `...` arguments to `handler(args, ...)`. It returns `true` if
the command was queued or its handler completed, and `false` if rejected,
vetoed or failed.

## Command management

Commands receive a parsed argument table `args`. Handler signature:
`function handler(args, ...) ... end` (see game event triggers above for the
extra parameters passed on `on=` execution).

- `Cogine_RegisterCommand(name, help, handler)` registers a command.
  - `name` must be a non-empty string without leading or trailing whitespace;
    `handler` must be a function. Invalid arguments raise `COGINE_ERROR`.
  - Duplicate names raise `COGINE_ERROR` and are rejected without overwriting
    the existing handler.
  - `help` is a string shown by `help` and `config` (defaults to `""`).
- `Cogine_UnregisterCommand(name)` removes a command. Missing names are ignored.
- `Cogine_GetAllRegisteredCommands()` returns a shallow copy of the registry
  map (`name -> { help = ..., handler = ... }`).

## Event bus

- `Cogine_RegisterEvent(event, handler)` appends a handler for `event` in
  registration order. Registering the exact same function reference twice for
  one event is ignored.
- `Cogine_UnregisterEvent(event, handler)` removes a handler. Unknown events or
  functions are ignored silently.
- `Cogine_RaiseEvent(event, ...)` invokes handlers in registration order with
  all arguments passed to `Cogine_RaiseEvent`:
  - Iteration runs over a snapshot, so handlers added or removed during a call
    do not skip other handlers for that call.
  - If any handler returns strictly `false`, remaining handlers are skipped and
    `Cogine_RaiseEvent` returns `false`. Other return values (including `nil`)
    do not stop dispatch.
  - Otherwise `Cogine_RaiseEvent` returns `true`, including when no handlers
    are registered.

### Built-in events

- `COGINE_ERROR(text, ...)` logs the error through the default logger at ERROR
  level and records it as the last error (see `Cogine_SetLastError` formatting
  rules below). The built-in listener returns `true`, so external listeners
  registered on `COGINE_ERROR` still run. Cogine raises this event instead of
  throwing Lua errors for framework failures.
- `COGINE_COMMAND_EXECUTE(command, args, spec, ...)` fires before a command
  handler runs (`spec` is the command's registry table). Any listener returning
  `false` vetoes execution. The built-in listener is registered first at load
  time and evaluates `args["if"]` as described above.

## Error recording

- `Cogine_GetLastError()` returns the most recently recorded error message as a
  string, or `nil` if none has been recorded in this session.
- `Cogine_SetLastError(msg, ...)` records a message. When extra arguments are
  supplied, formatting is attempted with `string.format` inside `pcall`; if
  formatting fails, the original `msg` is used. The stored value is always a
  string (`tostring` is applied last). Warnings printed via `Cogine_PrintWarning`
  (such as missing slash arguments or invalid `if` conditions) do not set it.

## Per-character configuration

Configuration is stored in `CogineConfig`, declared via
`## SavedVariablesPerCharacter` in `Cogine.toc` and persisted per character by
the WoW client. Only standard serializable value types (`string`, `number`,
`boolean`, nested tables) should be stored.

- `Cogine_GetConfig(key, default)` returns `CogineConfig[key]`, or `default`
  only when that value is `nil` (never assigned or deleted). A stored `false`
  is returned as `false`, not replaced by `default`.
- `Cogine_SetConfig(key, value)` stores `value` under `key`. Setting `value` to
  `nil` deletes the entry.

## Logging

Four severity levels exist (lower numbers are more severe):

| Level | Number | Label | Color code |
| --- | --- | --- | --- |
| Error | `1` | `ERROR` | `|cffff0000` (red) |
| Warning | `2` | `WARNING` | `|cffff9900` (orange) |
| Info | `3` | `INFO` | `|cffffffff` (white) |
| Debug | `4` | `DEBUG` | `|cff00ffff` (cyan) |

Messages with level greater than the logger's own `level` are filtered out.
Emitted lines have the form `|c<color>[Cogine][<LABEL>]: <message>|r`. When extra
arguments are passed, `string.format` runs inside `pcall`; formatting failures
fall back to `tostring(text)` without raising an error.

Each logger instance (`logger` returned by `Cogine_CreateLogger`) exposes:

- `logger.level`: its current numeric filter level.
- `logger:Error(text, ...)` (level 1), `logger:Warning(text, ...)` (level 2),
  `logger:Info(text, ...)` (level 3), `logger:Debug(text, ...)` (level 4).

Default logger functions:

- `Cogine_CreateLogger(level)` creates an independent logger. `level` must be
  an integer from `1` to `4`; invalid or missing values fall back to `3`.
- `Cogine_GetDefaultLogger()` returns the shared default logger. It always
  exists at level `3` immediately when Cogine loads (usable before login).
- `Cogine_SetDefaultLogger(logger)` replaces the shared default logger. Only
  valid Cogine logger instances are accepted; other values are ignored.
- `Cogine_PrintError(text, ...)`, `Cogine_PrintWarning(text, ...)`,
  `Cogine_PrintInfo(text, ...)`, `Cogine_PrintDebug(text, ...)` print through
  the current default logger at their respective levels.

Lifecycle: on `PLAYER_ENTERING_WORLD` for initial login or UI reload, Cogine
replaces the default logger with `Cogine_CreateLogger(Cogine_GetConfig("logLevel", 3))`
and unsubscribes from that event. Set `logLevel` via
`/cogine config set key=logLevel value=4` before `/reload` to persist it.

## Built-in slash commands

Cogine registers `/cogine`. Empty or whitespace-only input behaves as `help`:

- `/cogine help` prints `Cogine version: <version>` and every registered
  command sorted by name as `<name>: <help>`.
- `/cogine config` lists registered `config` subcommands sorted by name as
  `<name>: <help>`.
- `/cogine config get key=<key>` prints `Configuration: <key> = <value>`.
  Missing `key` prints a warning log; a key whose stored value is `nil` prints
  an error log (neither updates `GetLastError`).
- `/cogine config set key=<key> value=<value>` stores `value` under `key`.
  Missing `key` prints a warning log and writes nothing.

## Condition expressions

The `if=` string expression uses a built-in lexer, parser and evaluator rather
than `loadstring`. Supported syntax:

- Literals: integers, decimals (`12`, `3.14`, `.5`), single- or double-quoted
  strings (no escape sequences), `true`, `false`, `nil`.
- Global identifiers resolved from `_G` (for example `UnitClass`), dotted field
  access (`Player.Class`, `Player.Meta.Level`) and function calls with
  comma-separated arguments (`UnitClass("player")`, `UnitClass("player") == "WARRIOR"`).
  Zero-argument calls `f()` and dotted function calls `t.f(1, 2)` are supported;
  multi-return values are truncated to the first value.
- Parentheses `( ... )` for grouping.

Operator precedence from lowest to highest:

| Precedence | Operators | Associativity |
| --- | --- | --- |
| 1 | `or` | Left |
| 2 | `and` | Left |
| 3 | `==` `~=` `<` `<=` `>` `>=` | Left |
| 4 | `+` `-` | Left |
| 5 | `*` `/` `%` | Left |
| 6 | Unary `-`, `not` | Right |

Semantics to be aware of:

- **`and` and `or` do not short-circuit**: both left and right operands are
  evaluated before combining, so side effects or errors on the right side
  still happen. `and` yields `l and r`, `or` yields `l or r` (Lua semantics);
  `not` yields a strict boolean. A condition passes when the final value is
  neither `false` nor `nil` (`0` and `""` are truthy).
- Arithmetic and unary `-` require `number` operands (strings are not coerced).
  `<`, `<=`, `>` and `>=` require both operands to be numbers or both strings.
  `==` and `~=` use native Lua equality.
- Field access requires a table value and calls require a function value.
- All syntax, type and runtime errors are caught by the evaluator: the command
  is vetoed and a warning log is printed without throwing a Lua error.
