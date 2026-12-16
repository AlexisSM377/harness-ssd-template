# 022 — UI component library chosen by the human, with a skill per library

## Goal

Once the frontend framework is decided, find the best component libraries for
*that* framework, let the human pick one, several or none, and then give the
agents a skill (or official AI docs) for each chosen library. Until now the
library was one empty line in `docs/visual-direction.md` §5: nobody compared
options, and the skill search only ran for what was already installed.

## Existing skill considered

`emilkowalski/skills@pick-ui-library` (298K installs, audits pass/pass/pass) is
the closest one. Not used: React only, recommends a single option by design
("don't present a menu of options") and installs it. That contradicts both the
goal and the human gate. A local skill was written instead.

## Change

- Skill `harness-ui-library` (local, in `skills.lock`). Phase 1: context from
  `docs/product.md` and `docs/stack.md`, at most 4 questions, candidates per
  framework, live npm check, discard rules, 100-point score, 3–4 options plus
  "none", then stop. Phase 2: record, run `harness-stack-skills` per library,
  fallback to official MCP / `llms.txt`, usage rules in `docs/conventions.md`,
  install through a normal feature.
- `libraries.md`: candidates for React, Vue/Nuxt, Angular, Svelte, any
  framework/server HTML and mobile (npm data from 2026-12-15), PrimeUI license
  note, and the library skills: 7 proposable (pinned), 10 rejected with reason
  and alternative, and official AI docs for the rest.
- `docs/stack.md`: `ui_library:` frontmatter key, row in §5, new §5.1 with
  checkboxes and its own dated line.
- `init.sh`: warns when there is a UI, the stack is `approved`/`kept` and
  `ui_library` is `pending`; fails when it has a value without the dated human
  line. Silent when the key is missing (`docs/stack.md` is project-owned, so
  `--upgrade` never adds it).
- `detect-stack`: 31 more `ui` technologies. shadcn (and its Vue and Svelte ports)
  is detected from the `$schema` of `components.json`, since it leaves no
  dependency. Mobile libraries count as `mobile`, not `frontend`. A package.json
  script called `bootstrap` is not Bootstrap.
- Wiring: `harness-stack-advisor` (modes A and B, phase 2), `harness-stack-skills`
  (one skill per chosen library, profile section), `harness-product-design`
  (directions applied through the library theme), leader, implementer, C9, C11,
  AGENTS.md, README.
- `sources.md` rejection rule clarified: `@latest`, global installs and commands
  that run when the skill loads count as "unpinned"; a skill that documents the
  library's own CLI without `@latest` does not, if the project pins it as a dev
  dependency.

## Findings worth keeping

- The official `shadcn` skill has a Socket `fail` and runs
  `npx shadcn@latest info` on load. `shadcn-vue` does the same.
- PrimeVue 5 and PrimeNG 22 are commercial (free tier with conditions).
- `mantinedev/skills` HEAD documents Mantine 10 (alpha). Revision `607846d`
  covers 9.x, which is the stable one.
- `twbs/bootstrap` skills and `llms.txt` describe Bootstrap 6 (alpha).

## Known effects

- Projects that already use a newly detected library get a new stack
  fingerprint: after `--upgrade`, `init.sh` warns once that the stack changed.
- The review of the library skills is preliminary (audits, license, last change,
  version, risk patterns in every file). The full read is still step 7 of
  `harness-stack-skills`.

## Verification

`tests/ui-library-test.sh`, full suite. ShellCheck and macOS: CI.
