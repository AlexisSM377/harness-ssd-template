# 014 — Stack advisor and pnpm hygiene

## Goal

From an idea, recommend a stable, scalable, optimized stack that installs
without friction; for an existing project, diagnose and propose improvements,
always offering "keep and harden". pnpm for JS/TS.

## Change

- Skill `harness-stack-advisor` (+ `criteria.md`: weighted matrix, red flags,
  pnpm rules, other ecosystems, starting profiles). Two modes (idea / existing),
  writes `docs/stack.md`, stops for approval; phase 2 propagates the decision
  (AGENTS stack line, STATUS, architecture, conventions, init.config.sh, CI) and
  turns the plan into `pending` features. Versions must be verified at
  recommendation time, never from memory.
- `docs/stack.md`: `pending | proposed | approved | kept`, fingerprint, approval
  checkbox in the same format as spec approvals.
- `init.sh`: requires the doc; `approved|kept` without a dated human approval
  fails; unknown status fails; any `in_progress` feature without `approved|kept`
  fails; fingerprint drift and pending/proposed only warn.
- `scripts/stack-check` (offline): JS001 foreign lockfiles, JS002 missing
  pnpm-lock.yaml, JS003 packageManager not `pnpm@X.Y.Z`, JS004 Node unpinned,
  JS005 multi-package without pnpm-workspace.yaml, PY001/PY002 Python lock and
  version, DK001 unpinned base images (stage names and scratch ignored).
  Warn-only in `init.sh`. package.json read with node or python3, `|` separator
  (a tab separator collapsed empty fields — caught by the fixture).
- C9 checkpoint (stack conformity, dependencies via project manager, criteria,
  no duplicates, no new stack-check warnings); reviewer checklist; implementer
  dependency rules; AGENTS hard rules (stack decided first, pnpm always) and
  task-selection step 0; leader escalation rows; conventions section;
  settings `ask` for npm/yarn/bun installs; installer step 0; `--upgrade`
  treats `docs/stack.md` as project-owned.

## Verification

`tests/stack-advisor-test.sh`, plus two mutations (disabling the in_progress
gate and the approval check) that the test catches.

## Not verified

The advisor's recommendations themselves (LLM judgment) cannot be unit-tested;
the claim that pnpm 10 skips dependency lifecycle scripts unless approved is
from memory and should be confirmed against pnpm's docs when used.
