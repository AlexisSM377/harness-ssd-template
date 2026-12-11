# 018 — stack-diagram as an optional third project map

## Goal

Add [caru-ini/stack-diagram](https://github.com/caru-ini/stack-diagram) (diagrams
of the tech stack with official logos) without affecting projects that don't
use it: optional, pinned, installed only with explicit human approval.

## Review (2026-12-10, commit 7165b892bfabc6541da626d64e2821d6e007f971, v0.10.0)

- MIT. Python stdlib scripts: `fetch_icons.py` (network: svgl, GitHub,
  jsDelivr, vendor icon packages), `build.py` (inlines icons and fonts),
  `render_png.py` (Playwright, optional), `share.py` (uploads to a public
  gallery, stores a delete key in `~/.config/stack-diagram/`).
- skills.sh: Socket pass, Gen Agent Trust Hub pass, Snyk warn (W011, low 0.10:
  third-party SVG content). 3.5K installs, 3.2K stars.
- Harness score: 43/100 (origin 0, audits 8, installs 12, stars 8,
  maintenance 10, fit 5). Below 60 → install only on explicit human acceptance.
- Overlap with archify: different content (stack/services vs code structure);
  the skill text disambiguates.

## Change

- `project-maps stack [name]`: sources `docs/maps/src/<name>.stack.html` +
  `<name>.icons` (one fetch_icons spec per line; `name:generic/<glyph>` for the
  skill's generic glyphs, passed as `file://`). Checks every `%%ICON_x%%` has a
  spec before any network call; fetches only new/changed specs into
  `.stack-diagram/icons/<name>/` (gitignored: AWS/GCP/Azure icons are not
  redistributable); builds `docs/maps/<name>.html`; renders light and dark
  review PNGs to `.stack-diagram/check/` with Playwright, or Chrome headless
  (own profile) when Playwright is missing or cannot launch; records
  `docs/maps/stack-state.tsv` (docs/stack.md hash + detect-stack fingerprint).
- `status`: stale when the HTML is missing or older than its sources, when
  docs/stack.md or the dependencies changed, or when it was never verified.
  Index lists stack diagrams (type `stack`). `doctor` reports Python,
  Playwright/Chrome.
- Guard hook: the `.claude/skills` write check now looks at the destination
  (copying FROM a skill no longer asks); `share.py submit` asks.
- Sandbox: `project-maps stack` excluded (Chrome cannot start inside the Linux
  sandbox), like `render`.
- Found while testing: graphify indexed `.claude/` (skills' code in the
  project graph). New `template/.graphifyignore` excludes `.claude/`,
  `.archify/`, `.stack-diagram/` (verified with graphify 0.9.127).
- Docs: `docs-project-maps` §1 (review, install, gallery off) and §4 (workflow);
  stack advisor (draw the approved stack; current/target during migrations).

## Verification

- `tests/project-maps-test.sh`: fake skill (no network) covering install
  check, no-verifier stop before downloads, Chrome fallback (window from the
  canvas size, dark copy), Playwright path and broken-Playwright fallback,
  cache reuse and per-spec refetch, missing/unknown icons, invalid names,
  unresolved tokens, name collision with archify, status reasons, index,
  .gitignore. `tests/guard-test.sh`: destination-aware cases and share.py.
- Real run in a scratch project: `skills-lock install` at the pinned commit,
  6 real logos from svgl, HTML built (104 KB), Chrome screenshots inspected
  (light and dark), `skills-lock verify` clean, graph without skill code.

## Not verified

macOS; Playwright path with the real library; cloud vendor icon packages
(AWS/GCP/Azure); running inside the Claude Code sandbox.
