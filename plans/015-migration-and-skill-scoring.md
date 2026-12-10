# 015 — Directed stack migration and skill scoring

## Goal

When a project already has a stack and the team picks a specific target
("migrate from X to Y"), make the migration safe and incremental, and search
the best-rated skills for the target and for the migration itself.

## Change

- `harness-stack-advisor` Modo C (+ `migration.md`): validate the target without
  reopening the decision (red flags reported with evidence and one alternative;
  the human decides), mapping table per piece with the official migration
  guide/codemod for the exact versions, strategy (incremental by default,
  strangler fig, big bang only when small, expand/contract for data), safety net
  (parity tests through interfaces that do not change, metric baseline), phases
  as `migracion-*` features (preparation → coexistence → modules in graph order
  → cutover → cleanup), each green and reversible, rollback per phase, done
  criteria, stop signals.
- `docs/stack.md`: `mode: migration`, `status: migrating`, §6.1–6.6.
- `init.sh`: `migrating` requires the dated human approval, allows
  `in_progress`, and skips fingerprint drift (stack and skills profile) until
  the migration is closed; a profile not in migration mode warns.
- `harness-stack-skills`: migration mode (target stack + "Migración" need,
  temporary skills marked and uninstalled at cleanup, max 3), and a 100-point
  score built only on signals skills.sh and GitHub actually expose: official
  origin 30, skills.sh security audits 20 (any `fail` rejects), installs 20,
  stars 10, maintenance 10, version fit 10; propose only ≥ 60, best per need,
  originals over forks, Trending/Hot only for discovery.
- C9 + reviewer: migration phase green, parity tests pass, rollback possible.
- leader escalation rows, AGENTS step 0, README, catalog.

## Facts checked (skills.sh, 2026-12-10, via its pages/docs)

Per skill: Installs (deduplicated, from anonymous CLI telemetry), GitHub Stars,
First Seen, Security Audits (Gen Agent Trust Hub, Socket, Snyk; pass/warn/fail);
an Official section; no ratings or reviews. The API requires a Vercel OIDC
token and `npx skills find` output is undocumented, so the score relies on the
public skill page and the repository clone.

## Verification

`tests/stack-advisor-test.sh` (migrating with/without approval, drift skipped,
profile in/out of migration mode, back to approved), two mutations caught.

## Not verified

The advisor's migration plans and the scores themselves are LLM judgment over
live data and cannot be unit-tested.
