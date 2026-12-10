# 013 — Project maps: graphify graph for agents, archify diagrams for people

## Goal

As the project grows, keep (a) a code knowledge graph agents query instead of
grepping, and (b) human-readable diagrams to explain the project.

## Change

- `template/scripts/project-maps`: `status | graph | render [name] | analysis | doctor`.
  - Graph: `GRAPHIFY_BACKEND=none graphify extract . --code-only` first, then
    `graphify update .` (help text: "no LLM needed"). Both overridable in
    `init.config.sh`. Staleness = code files newer than `graph.json`
    (docs/specs/progress/.claude/build output ignored).
  - Diagrams: `docs/maps/src/<name>.<type>.json` → `archify finalize` →
    `docs/maps/<name>.html`; index regenerated between `maps:index` markers in
    `docs/maps/README.md`; state (`maps-state.tsv`) = stack fingerprint,
    `docs/architecture.md` hash, done-feature count. Any change → warning.
  - `ARCHIFY_UPDATE_CHECK_DISABLED=1` always.
- Skill `docs-project-maps`: setup with human approval, graph usage commands,
  base diagram set, "derive from code, edit don't recreate", lifecycle.
- `graphify install` is NOT run by default (writes CLAUDE.md/AGENTS.md and
  settings.json hooks). Opt-in path documented; new `skills-lock adopt` registers
  tool-installed skills with a hash.
- Wiring: `init.sh` (warn only), leader close-out step 16, explorer/implementer
  use the graph first, AGENTS map, `.gitignore` (cache, graph.html, .archify/,
  finalize summaries), `--upgrade` treats `docs/maps/*` as project-owned,
  `harness-stack-skills` proposes both tools.

## Sources

Graphify-Labs/graphify (v8 branch: `__main__.py`, `install.py`, `pyproject.toml`,
docs vibe-coding page) and tt-a1i/archify (`archify/SKILL.md`, code-analysis
USAGE.md, schemas README), read-only. The graphify docs page contains an
"Agent Instructions" block asking agents to POST feedback; ignored.

## Verified with the real graphify (2026-12-10, run by the user)

- `GRAPHIFY_BACKEND=none graphify extract . --code-only` works offline (AST only)
  but writes only `graph.json`; `GRAPH_REPORT.md` needs `graphify cluster-only .`
  → default build command now runs both; `graph` fails if the report is missing.
- `cluster-only` with `GRAPHIFY_BACKEND=none`: no LLM ("Token cost: 0"),
  communities keep "Community N" placeholders.
- `graphify update .` is incremental ("re-extracting 1 of 2 scanned files") and
  regenerates `graph.json`, `graph.html` and `GRAPH_REPORT.md`.
- `graphify-out/` also holds cache, many `.graphify_*` state files,
  `manifest.json` and a dated backup dir per update → `.gitignore` now
  whitelists only `graph.json` and `GRAPH_REPORT.md`.
- graphify auto-uses any API key in the environment, so `GRAPHIFY_BACKEND=none`
  is set on every default command.

## Verified with the real archify (2026-12-10, commit 528adc47, run by the user)

- `skills-lock install archify https://github.com/tt-a1i/archify <sha> archify`
  cloned from GitHub, pinned the commit, copied the skill (~26 MB, vendored
  runtime, no `pnpm install` needed) and `skills-lock verify` passed.
- `archify doctor` passes offline on Node 26 (all renderers, finalize,
  browser-check runtimes).
- archify's own `package.json`/`package-lock.json` under `.claude/` do not leak
  into `detect-stack`, `stack-check` or `audit-deps`.

Read from its docs and source, and adapted:

- `finalize` runs `browser-check`, which needs Chrome/Chromium (looked up as
  chrome, google-chrome(-stable), chromium(-browser), or `ARCHIFY_CHROME`); a
  skipped stage is a failure → `render` checks for a browser first, `doctor`
  reports it.
- `meta.output` is required even when the output path is passed on the CLI →
  `render` requires `docs/maps/<name>.html` and says so before calling archify.
- `--quality` must match `meta.quality_profile` (dense ERDs start at
  `standard`) → read from the source, default `showcase`.
- Browser evidence is bound to the artifact bytes; re-running into the same
  evidence location conflicts → each run uses a fresh
  `--out-dir .archify/render/<name>/<stamp>-<pid>`, older ones pruned on success.
- `finalize` leaves `<stem>.delivery.json` next to the HTML (and, without
  `--out-dir`, `.finalize.json`, `.finalize-summary.json`,
  `.browser-check.json`) → all ignored.

End to end (run by the user): `apply-template.sh --upgrade` updated the 3
changed files on an existing project; `project-maps render` on archify's
`web-app` example produced `docs/maps/arquitectura.html` with every gate
passing (validate, deliver, check, browser-check) using google-chrome; the
index and `init.sh` report it up to date. The HTML (~930 KB) is self-contained
(only outbound links to archify's GitHub, no loaded resources), and
`arquitectura.delivery.json` does contain local absolute paths, which confirms
it must stay ignored.

`code-analysis prepare` on a 3-file TypeScript project with a planted
Clean Architecture cycle (application ↔ infrastructure):

- With archify's default config it analyzed **312 files / 797 findings**: the
  defaults exclude node_modules, dist, venv… but not `.claude/`, so archify's
  own skill code was analyzed. The planted cycle was found but buried.
- Its docs say the output "can include local evidence. Keep the output
  directory local", and the receipt carries absolute paths.
- Fix: `project-maps analysis` writes `.archify/analysis.config.json` with
  archify's own default `exclude` (arrays replace defaults, they do not merge)
  plus `.claude/`, `graphify-out/`, `.archify/`, `docs/maps/`; an optional
  `MAPS_ANALYSIS_CONFIG` keeps the team's thresholds/rules and still gets those
  exclusions. Output moved to `.archify/analysis/` (ignored), no longer linked
  from the versioned index.
- After the fix: **3 files, 2 findings (the planted cycle at file and module
  level), 2 s** (18 s before).

## Not verified

macOS (BSD tools, Chrome path); CI containers (may need
`ARCHIFY_CHROME_NO_SANDBOX=1`); the py/java/go/rust analysis adapters.
