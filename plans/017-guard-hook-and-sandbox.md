# 017 — Guard hook and Claude Code sandbox

## Goal

Close the gap left by prefix-matched permission rules (`grep . .env`,
`python3 -c "open('.env')"`, `npx "skills" add`, `git clone … .claude/skills/x`).

## Facts checked (Claude Code docs, 2026-12-10, via the claude-code-guide agent)

- PreToolUse command hooks: `hooks.PreToolUse[].matcher` (`Bash|Read|…` is an
  exact list), `$CLAUDE_PROJECT_DIR` available, stdin `tool_name`/`tool_input`.
  Exit 2 blocks before permission rules (even over `allow`); JSON
  `permissionDecision: "ask"` forces a prompt. Hooks run outside the sandbox.
- Permission matching splits compound commands, but rule text still has to
  match (`cat .env` ≠ `grep . .env`). `Read(**/.env)` matches any depth;
  `Read(./.env)` only the root.
- Sandbox: `sandbox.enabled`, `autoAllowBashIfSandboxed`, `excludedCommands`,
  `filesystem.denyRead/allowWrite`, `network.allowedDomains`. macOS Seatbelt;
  Linux/WSL2 need bubblewrap **and socat**; native Windows unsupported. Reads
  are allowed machine-wide by default (except ~/.ssh, ~/.aws…), so project
  `.env` needs `denyRead`. `.claude/settings*` and `.claude/hooks` are
  write-protected inside it. Chromium cannot start inside the Linux sandbox.
  Missing prerequisites → runs unsandboxed silently unless `failIfUnavailable`.

## Change

- `.claude/hooks/guard` (bash; JSON via node or python3): deny reading/sending
  secrets by any command or file tool, skills CLI installs (quotes, compound
  commands, any runner), forced push, `npm audit fix --force`; ask for other
  `.env`/key mentions, writes into `.claude/skills/`, new skill files,
  `skills.lock`, settings and hooks. Commands are split into words with quotes
  and separators removed, reduced to the last path component. Unreadable input
  → no decision (stderr note).
- settings.json: `Read(**/…)` rules, the hook, and the sandbox enabled with
  `autoAllowBashIfSandboxed: false` (keeps prompts), `render` excluded (Chrome),
  pnpm/uv caches writable, network limited to npm, GitHub, PyPI, OSV.
  `failIfUnavailable` deliberately not set (would block Windows/missing deps).
- init.sh: requires the guard; warns when sandbox prerequisites are missing
  (Linux bubblewrap/socat, native Windows), silent in CI.
- Installer marks `.claude/hooks/*` executable; CI lints the hook.

## Verification

`tests/guard-test.sh`: 70+ cases (deny/ask/pass) across Bash, Read, Grep,
Edit, Write, NotebookEdit, node and python3 runtimes, unreadable input, init.sh
sandbox warning and missing guard; 4 mutations caught. While writing it, a
first regex missed the second `.env` in `cat .env.example .env` and quoted
`npx "skills" add` slipped through: replaced by word splitting.

## Not verified

The hook and sandbox running inside a real Claude Code session (needs a new
session in a project); that `filesystem.denyRead` accepts `./`-relative paths;
pnpm through the sandbox proxy; the sandbox on this machine (socat missing).
