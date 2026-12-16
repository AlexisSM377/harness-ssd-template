# 023 — Flow diagrams in Spanish (diagram-design) and UI Skills

## Goal

1. Flow diagrams that explain *how the system works* to anyone, to present the
   project. Made with
   [cathrynlavery/diagram-design](https://github.com/cathrynlavery/diagram-design),
   100% in Spanish. graphify, archify and stack-diagram stay: each one answers a
   different question.
2. Use [ibelick/ui-skills](https://github.com/ibelick/ui-skills) to improve UI
   development.

## Review (2026-12-15)

**diagram-design**, commit `649625125295c9befca4151a6c06838d2f735fd4`, v2.6, MIT.
342 files, 6.8 MB: example HTML, Markdown guides, 12 stdlib Python scripts
(Playwright only to export). 46.2K installs, 82.3K stars, pass/pass/warn (Snyk
W011, medium 0.30: `report_issue.py` lists public GitHub issues). Harness score
49/100 (origin 0, audits 8, installs 16, stars 10, maintenance 10, fit 5). Below
60, so it would need explicit human acceptance per project. **The template owner
decided to bundle it** ("sí o sí", 2026-12-15): every project gets it.

**ui-skills** is now a website, a CLI and an MCP server. Its own skills moved to
`ibelick/skills` on 2026-11-30 (`9cbc21ecaadc099e4ba6478b051b615cbe9d066a`, MIT).
- `baseline-ui`, `fixing-accessibility`, `improve-ui`, `fixing-motion-performance`:
  read in full, instructions only, pass/pass/pass, 65/100 each. The owner decided
  to bundle the last three (2026-12-15); `baseline-ui` needs Tailwind + React, so it
  stays a candidate.
- From the 887 skills in its catalog, the best one per interface technology was
  pre-reviewed (signals, licence, dates, all files scanned for commands, URLs,
  hidden text and agent-directed instructions; long `SKILL.md` files read only in
  part, so the leader must read them in full before proposing) → 16 candidates, proposed by detected stack with the usual human checkbox. Rejected
  with the reason: 6 popular ones (`@latest`, global installs, Snyk `fail`).
- `ui-skills-root`, `npx ui-skills get/start`, MCP `get_skill`: rejected. They load
  unpinned third-party instructions at run time, which bypasses the human gate.
- The registry JSON and the component directory are useful to discover candidates.

## Change

- `project-maps flow [name]`: source `docs/maps/src/<name>.flow.html`. Runs three
  checks (Spanish, the skill's `self_check.py --offline`, its
  `verify_geometry.py`), reports all failures at once and publishes
  `docs/maps/<name>.html` only if everything passes. Screenshot in
  `.flow-diagram/check/` with Playwright or Chrome; with neither, it publishes and
  says that nobody has looked at it. State in `docs/maps/flow-state.tsv`
  (product.md hash, closed features). `status`, `doctor` and the index cover it.
- `template/.claude/skills/diagram-design/`: verbatim copy of the reviewed commit
  (checked with `diff -r`) plus `LICENSE` and `THIRD_PARTY_LICENSES.md`, locked in
  `skills.lock`. `skills-lock remove` opts a project out and `--upgrade` respects it.
- Bundling 342 files required:
  - `apply-template.sh` copies files without placeholders byte for byte (BSD `sed`
    adds a final newline, which would break the locked hash on macOS), hashes the
    template in one batch and does not print one line per skill asset.
  - `skills-lock` hashes in one batch. Same hash format, existing locks stay valid.
  - `template/.claude/skills/.gitattributes` (`* -text`): some upstream files have
    CRLF, and a project with `core.autocrlf` would change them.
- `status` asks for a flow diagram only once a feature is closed.
- `check_flow.py` (stdlib): `lang="es"`, English words with the Spanish
  alternative, missing accents and ñ (also in capitals), `SI` → `SÍ`, missing `¿`/`¡`,
  unfilled placeholders. Covers `<title>`, `<desc>` and ARIA text. Brand names are
  declared per diagram (`nombres-propios`) and printed for the human.
- `plantilla-flujo.html`: Spanish starting point, 1280x720, system fonts.
  `ejemplo-flujo.html`: a finished one; the tests run the real skill's checks on it.
- Overrides of the skill, in `docs-project-maps` §1: no style questionnaire, never
  edit its `style-guide.md` (it would break `skills-lock verify`), no Google Fonts,
  no issue reporting. The guard asks before `report_issue.py`.
- Work dir is `.flow-diagram/`, not `.diagram-design`: the skill reads a project
  file with that name as a profile marker.
- No Mermaid, PlantUML or ASCII for these diagrams. (The template never used
  Mermaid, but nothing told the agent not to.)
- `template/.claude/skills/{fixing-accessibility,improve-ui,fixing-motion-performance}/`:
  verbatim copies plus `LICENSE`, locked. The implementer and the reviewer use the
  first and the last one; `improve-ui` runs only its audit (§1-§5), because its
  `design-plans/` would replace the spec.
- `detect-stack`: new `react-router`, `react-three-fiber` and `gsap` tags.
- `sources.md`: §"Candidatas por tecnología de interfaz" keyed by `detect-stack`
  tag, the rejections, and the catalog with a read-only query command. `harness-ui-library`: component directory for React.
- `stack` and `flow` share the name-collision check (`other_source`).

## Verification

- `tests/ui-library-test.sh`: every candidate has a pinned revision, a correct sum
  of 60 or more and a tag that `detect-stack` really emits.
- `tests/flow-diagram-test.sh` (fake skill, no network), `tests/guard-test.sh`
  (reports ask; the catalog command in `sources.md` is allowed),
  `tests/project-maps-test.sh`.
- Real run in a scratch project: `skills-lock install` at the pinned commit, a
  swimlane in Spanish, Chrome screenshot inspected. The real `self_check.py`
  caught two labels wider than their box, fixed in the source.
- Checker against the harness' own Spanish docs: every hit was real English or a
  missing accent.

## Not verified

macOS, ShellCheck (CI); Playwright with the real library; running inside the
Claude Code sandbox. The word list is finite: the checker catches the usual
English, not all of it, so the screenshot is still reviewed.
