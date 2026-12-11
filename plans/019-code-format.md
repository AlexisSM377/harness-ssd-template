# 019 — Code formatting for everything the agent writes

## Goal

Code written by the agent must come out formatted, not crammed together.
Use [oxfmt](https://oxc.rs/docs/guide/usage/formatter.html) where it applies;
for other languages use their official formatter; where none exists (or it
is not installed) the agent formats by hand following a skill.

## Design

Three levels:

1. **oxfmt** (Oxc, Prettier-compatible): JS, TS, JSX, TSX, JSON/JSONC/JSON5,
   CSS/SCSS/Less, HTML, Vue, Svelte, Astro, GraphQL, YAML, TOML, Markdown, MDX,
   Handlebars. Installed per project: `pnpm add -D --save-exact oxfmt`.
2. **Official formatter per language**, if installed: ruff (or black), gofmt,
   rustfmt (edition from Cargo.toml), shfmt, clang-format, google-java-format,
   ktfmt, dart format, swift-format, mix format, terraform fmt, stylua, zig fmt,
   pint, rubocop (Layout only), csharpier.
3. **The agent**, with the rules in `harness-code-format` §4 (style guide per
   language, `.editorconfig`, 100 columns, one statement per line…), for SQL,
   R, Scala, Haskell, XML, Dockerfile, Makefile… and for level-2 languages
   whose formatter is missing.

## Change

- `template/scripts/format`: `format [paths]` writes, `--check` only checks
  (exit 1 if anything is unformatted or a formatter fails), `--tools` lists
  formatters and install hints, `--hook <file>` is the hook's mode. Files come
  from `git ls-files -co --exclude-standard` (or `find` without git), grouped
  per tool and passed as explicit NUL-separated lists. Never formats harness
  files (every path in `.claude/harness-manifest.tsv`), `.claude/`, `docs/`,
  `specs/`, `progress/`, generated maps, dependencies or lockfiles, plus
  `FORMAT_EXCLUDE` patterns. Only uses installed binaries (oxfmt from
  `node_modules/.bin` or PATH); never `npx`, never downloads. Missing
  formatters are reported, not failures. Relative paths resolve from the
  caller's directory.
- `template/.claude/hooks/format`: PostToolUse hook for `Edit|Write` (the
  integration oxc recommends for coding agents). Formats the edited file;
  silent on success. Through `additionalContext` it reports syntax errors
  (formatter output) and, once per session and language, missing formatters
  or languages without one, pointing to the skill. Never blocks or fails.
- `template/.claude/skills/harness-code-format/SKILL.md` (local, in
  skills.lock): rules (formatter owns formatting, config in files, re-read
  after the hook, Bash-created files, no mass reformat mixed with features),
  setup per stack, hook messages, manual formatting rules.
- `template/.oxfmtrc.json` (ignorePatterns for harness files, so a plain
  `oxfmt` run does not touch them) and `template/.editorconfig`. Both are
  project-owned in `apply-template.sh`: `--upgrade` never overwrites them.
- `FORMAT_CMD` / `FORMAT_EXCLUDE` in `init.config.sh`; `init.sh` runs
  FORMAT_CMD after lint (empty → warning, so existing projects don't break)
  and requires `scripts/format` and the hook.
- Checkpoint **C10 — Formato del código**; reviewer, implementer and leader
  updated; AGENTS.md rule and map rows; `docs/conventions.md` "Formato del
  código"; `docs/stack.md` §5 row; stack advisor (install the formatter and set
  FORMAT_CMD when the stack is approved) and criteria; commented formatter
  installs in the project CI; README section.

## Verification

- `tests/format-test.sh` (fake formatters, isolated PATH): routing per
  language, harness/manifest/dir/FORMAT_EXCLUDE/lockfile/node_modules
  exclusions, git `.gitignore`, `--check` exit codes and messages, explicit
  paths, subdirectory calls, syntax errors, hook output (silent on success,
  syntax error, missing formatter, no-formatter language once per session,
  harness files, non-code files, files outside the project, invalid input),
  `init.sh` with and without FORMAT_CMD, settings/permissions/config
  installed, `--upgrade` keeps the project's `.editorconfig`/`.oxfmtrc.json`.
- Real run in a scratch project with oxfmt 0.82.0 (`pnpm add -D
  --save-exact oxfmt`): crammed TS, CSS, YAML and JSON formatted; `--check`
  fails before and passes after; AGENTS.md untouched; hook formats a written
  file silently and reports a real syntax error with oxfmt's diagnostic.

## Not verified

Real ruff/gofmt/rustfmt and the other level-2 formatters (not installed on
the test machine; their flags come from their documentation); macOS; live
Claude Code hook execution.
