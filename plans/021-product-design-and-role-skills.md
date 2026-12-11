# 021 — Product and visual direction, and skills per role (front, back, fullstack)

## Goal

Features and UI built with the harness should not come out generic. Two
causes: the agent fills undecided things with defaults (who it is for, what
things are called, tone, look), and skill search only covered technologies
and cross-cutting needs, not the craft of design, frontend and backend.

## Change

- `template/docs/product.md` (new, project-owned): users, problem and current
  alternative, differentiators, key tasks, domain vocabulary, business rules,
  voice, surfaces, non-goals, constraints. `status: pending | proposed |
  approved | skipped`, dated human approval like `docs/stack.md`.
- `template/docs/visual-direction.md` (new, project-owned): chosen visual direction as
  tokens (color with contrast, type, spacing, radius, motion), layout,
  base components, required states (empty, loading, error, success, no
  permission, long content), UI copy rules, accessibility floor and a
  project "forbidden patterns" list. `status: pending | proposed | approved |
  not-applicable`, `direction:`.
- Skill `harness-product-design` (local, registered in `skills.lock`):
  Phase 1 interviews the human in rounds (≤6 numbered questions, each with a
  recommended answer; facts are looked up, decisions are asked) and writes
  `docs/product.md`. Phase 2 (if there is a UI) proposes 2–3 directions that
  differ in substance, grounded in the product's world, self-critiques them
  against `generic-tells.md`, lets the human choose, writes `docs/visual-direction.md`
  and adds a `sistema-de-diseno` pending feature to bring tokens into code.
  Also backend rules: domain names, rules in `domain`, stable error codes,
  no speculative configurability. `generic-tells.md`: visual, copy, UX and
  backend tells.
- `scripts/detect-stack --roles`: frontend, mobile, backend, data with their
  technologies (`ui` category counts as frontend; pandas/numpy are not data).
- `init.sh`: requires both docs; warns (never fails) while the product is
  undefined, and when a UI is detected without visual direction or with
  `not-applicable`; fails on `approved` without dated approval or unknown
  status (same pattern as the stack gate).
- Checkpoint C11 (product vocabulary/rules, tokens only, states, real copy,
  accessibility floor, no generic tells, UI review skill findings resolved);
  C1 now lists 9 docs. Agents: spec_author stops without approved/skipped
  product (and approved design for UI features) and writes state
  requirements; implementer reads both; reviewer checks C11; leader table and
  startup. AGENTS.md: rule, map rows, start order product → stack → design.
  Requirements template example for an empty state.
- `harness-stack-skills`: new step "per role" (visual design build/review,
  frontend, backend and API, database; product is covered by the local skill,
  PRD/spec skills are rejected as overlapping the spec gate). `sources.md`:
  queries per role and a reference list reviewed on 2026-12-10 (skills.sh
  signals, license, last change, every file read): 12 proposable candidates
  with pinned 40-char revisions and scores, 7 rejected with reasons
  (`impeccable` downloads a binary and ships minified JS; `taste-skill`,
  `design-mobile-apps` and `domain-modeling` have a `fail` audit;
  `brainstorming` commits by itself; spec/PRD skills overlap). Profile
  template gains a "Skills por oficio" section.
- `harness-stack-advisor` Mode A reads `docs/product.md` instead of
  re-asking. `apply-template.sh`: both docs are project-owned.
- `tests/format-test.sh`: isolated PATH built from symlinks without any real
  formatter, so it no longer skips on machines with shfmt/ruff installed.

## Verification

- `tests/product-design-test.sh`: `--roles` for web+data, Python API,
  fullstack+mobile (order), mobile, empty; template ships docs and skill with
  the project name; init.sh for every status of both docs (warn/ok/fail),
  UI-dependent warnings, missing doc; `--upgrade` keeps edited docs with an
  old manifest hash and copies them into older projects; C11 and agent
  references; every reference candidate has a 40-char revision.
- Mutation testing: 14 mutations of init.sh, detect-stack and apply-template,
  all detected.
- Full suite, ShellCheck `--severity=warning` clean.

## Review round (2026-12-11)

Two independent reviews (bash correctness, instruction coherence) and a real
headless Claude Code session on a scratch project. The session routed a new
idea to Phase 1 and asked 6 numbered questions without writing code, but it
also recommended answers for facts (current alternative), which a quick "sí"
would have approved. Fixes:

- `docs/design.md` renamed to `docs/visual-direction.md`: `docs/design.md` is
  a common file name in existing projects and clashed with each spec's
  technical `design.md`. Both docs carry a `harness:` frontmatter marker;
  init.sh only reads a doc that has it and warns otherwise (a project's own
  `docs/design.md` with `status: draft` no longer breaks init.sh).
- Frontmatter parsing (product, visual direction and stack) tolerates CRLF,
  BOM, quotes and trailing spaces.
- `skipped` (both docs) and `not-applicable` now require the dated human
  approval, like `kept` in `docs/stack.md`: an agent can't clear a gate by
  editing one line. Visual direction gained `skipped`.
- init.sh fails when a `spec_ready` or `in_progress` feature exists without a
  defined product. On `--upgrade`, features already `spec_ready` or
  `in_progress` when `docs/product.md` arrives are written to its `exenta:`
  line (warn only, C11 N/A), mirroring the stack gate's exemption.
- UI detection also reads the surfaces ticked in `docs/product.md` §8
  (server-rendered Django/Rails/Laravel apps), and a failing
  `detect-stack --roles` warns instead of concluding "no UI".
- `--roles`: React counts as web only if a manifest without react-native or
  expo uses react-dom (React Native and Ink CLIs are no longer "frontend");
  GraphQL counts as backend only with a server package (not `@apollo/client`).
- Interview: decisions carry a recommendation; facts (current alternative,
  differentiator, business rules, constraints) are asked openly and recorded
  as **(supuesto)** when unknown; spec_author marks requirements that rest on
  one.
- Phase 2: documents an existing UI instead of redesigning it; asks the
  minimum about users when the product is skipped; the preview may load the
  proposed fonts from their CDN; directions include icons, imagery and dark
  mode. The `sistema-de-diseno` feature is created after approval (next id,
  before UI features, `STATUS.md` synced; `rediseno-<direction>` on a
  redesign) and its scope includes disabling the framework's default palette
  (Tailwind v4 `--color-*: initial`).
- Start order is product → stack → skills → visual direction, so design
  skills are installed before Phase 2. `CLAUDE.md` and `GEMINI.md` startup
  steps include product, stack and visual direction; `apply-template.sh`
  prints product first.
- C11 applies to what the feature adds or changes, one list of states (the
  ones the spec requires, from §6), mobile accessibility equivalents, focus
  and keyboard via e2e or noted for manual check. The reviewer's search for
  loose values excludes the tokens file and covers `hsl`/`oklch`, Tailwind's
  default palette, arbitrary values, Flutter and SwiftUI. The implementer
  treats `docs/visual-direction.md` as the brief over any installed design
  skill.
- `tests/format-test.sh` derives the formatter list from `scripts/format`
  and links `bash` explicitly.

Verification: new cases for all of the above (half-ticked approvals,
quotes/CRLF/BOM, foreign doc, §8 surface, failing `--roles`, spec_ready gate
and exemption, upgrade exemption, React Native, monorepo, Ink, Apollo client
vs server); 17 mutations, 16 detected and 1 equivalent (explicit CR strip is
also covered by the trailing-whitespace strip); full suite, ShellCheck and
`git diff --check` clean.
