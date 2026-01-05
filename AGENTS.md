# AGENTS.md

Guidelines for AI coding agents working on Cogine, a World of Warcraft
command and automation framework add-on. See `docs/API.md` for the public API
reference and `README.md` for user-facing usage.

## Runtime and design constraints

- Target **Lua 5.1** exactly: never use Lua 5.2+ syntax or semantics (`goto`,
  `//`, bitwise operators, `_ENV`, native `table.pack` or `table.unpack`).
- **Never use `loadstring` / `load`** for `if=` conditions; Cogine evaluates
  them with its AST interpreter in `lib/expression.lua` (`_Cogine_Evaluate`).
- Zero third-party runtime dependencies; only WoW APIs and Lua stdlib.
- Expose APIs as flat globals: `Cogine_*` for public, `_Cogine_*` for internal.
  Do not add a `Cogine` table namespace. Keep `CogineConfig` as the per-character
  SavedVariables global declared in `Cogine.toc`.
- Keep the `## Interface` values in `Cogine.toc` unchanged unless the user
  explicitly asks to change them.

## Build, lint and test commands

- `just check` — runs `luacheck lib etc main.lua spec` and `busted`. Must pass
  with 0 warnings and 0 failures before committing.
- `just lint` / `just test` — run lint or tests alone.
- Single test file: `busted spec/command_spec.lua` (with Lua 5.1 active).
- `just build` — packages with `wowpack` (optional; not needed for tests).

Always run Lua tools under **Lua 5.1**, not system Lua 5.5 (`luacheck` 1.2
crashes on Lua 5.5). If `luaver` is installed, select matching Lua and
LuaRocks versions first so `lua`, `luacheck` and `busted` all use 5.1:

```sh
luaver use 5.1.5
luaver use-luarocks 3.11.1
just check
```

CI (`.github/workflows/ci.yml`) runs `just lint` and `just test` on Lua 5.1.

## Load order and static checks (`spec/toc_spec.lua`)

`Cogine.toc` is authoritative for WoW loading and for the integration specs.
Architecture layers (exact list lives in `Cogine.toc`):

1. `lib\` modules in dependency order: `error` and `config` first, then `event`,
   `logging`, `expression`, `command`.
2. `etc\` wiring next: `events.lua` then `commands.lua`.
3. `main.lua` last, followed by a trailing newline (`toc_spec.lua` matches
   the literal string `"\nmain.lua\n"`).

Non-obvious rules when editing `.toc` or adding modules:

- Use **backslash paths** in `.toc` as required by WoW (e.g. `lib\newmod.lua`).
- `toc_spec.lua` scans non-comment lines for `_?Cogine_%w+` references and
  asserts that any file defining a global precedes every file using it, even
  inside function bodies. Define globals at **column 0** as
  `function Cogine_Foo(...)` or `Cogine_Foo = function(...)` and place the
  file earlier in `.toc` than all callers. Avoid cross-layer cycles.
- Declare new writable globals in `.luacheckrc` `globals`, and WoW APIs used
  in code (or Busted helpers) in `read_globals` (`std = "lua51"`).
- Integration tests in `spec/integration_spec.lua` load `.toc` files with
  `loadfile` against mocked WoW frames. Add or extend mocks in that spec and
  unit specs whenever you call a new WoW API or `CreateFrame` method.

## Error handling and behavior invariants

- Never `error()` or `assert()` on bad user command strings, unknown commands,
  duplicate registrations or condition failures. Raise `COGINE_ERROR` via
  `Cogine_RaiseEvent` instead and keep `Cogine_ExecuteString` returning a
  boolean without throwing. Keep handler calls wrapped in `pcall`.
- Use `Cogine_PrintWarning` for non-fatal warnings (missing `key=`, invalid
  `if` expressions). Warnings must not overwrite `Cogine_GetLastError()`.
- Preserve `false` in `Cogine_GetConfig` (fall back only on `nil`) and keep
  `on=` queues persistent (each game event runs all queued commands in FIFO
  order, calling `handler(args, event, ...)`).
- Reusable framework modules belong in `lib/`, built-in command/event wiring
  in `etc/`, and slash/lifecycle bootstrap in `main.lua`.
- Update `docs/API.md`, `README.md` and Busted specs in the same change as any
  public API or syntax behavior change.

## Formatting

- Write code, comments, tests and docs in **English**. Commit messages must
  also be in English using Conventional Commits.
- Indent with 4 spaces (2 spaces in YAML); use `LF` line endings, a final
  newline, no trailing whitespace (`.editorconfig`).
- Max line length: `120` columns for Lua (enforced by `luacheck`), `88` for
  Markdown including tables and code blocks.
