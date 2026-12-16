# 026 — Fixes drawn from two real projects

## Goal

Two real projects use the harness (one with 20 features, one with 24 and several
agents at work). Read their harness files (notes, reviews, configuration), reproduce
on copies what got in the way, and fix it in the template. The projects themselves
were only read.

## Findings and fixes

| Finding | Evidence | Fix |
|---|---|---|
| Two features in parallel, allowed by the human, left `./init.sh` red and stopped it before the remaining checks | Current state of one project | `MAX_IN_PROGRESS` in `init.config.sh` (1 by default, raised only by the human). The message names the features and the way out |
| Upgrading an old project gave 16 conflicts and left it half-updated (old `init.sh`, new scripts). 12 of the 16 files had never been touched | Upgrade on a copy | Files that match any earlier version in the template's git history are updated; changes on both sides are merged (3-way, JSON by structure, lists by adding lines) when the file is committed. Real clashes mark only the clashing parts. Now 1 conflict in each project |
| `spec_author` set `spec_ready` before the approval, which `init.sh` rejects | Instructions against `docs/specs.md` | The feature stays `pending`; `init.sh` lists the specs waiting for approval, and the leader moves them |
| A requirement written `- **R8** **(question 2)**: …` was invisible until the feature was closed, and caused a rejection | Review of one feature | The validator reads the usual variants, names the missing rows, and warns from `spec_ready` on |
| The guard blocked commands that only mentioned `.env` in a document or in code (`.env(`) | Implementer's notes | Text is separated from commands: heredocs that are only written to a file, commit messages, search patterns. 23 checks that real reads are still blocked |
| `audit-deps` could not skip inherited code, so the project stopped using it | Implementer's notes | `AUDIT_EXCLUDE`, always reported. Accepted risks are also found when auditing a subfolder |
| All 5 finished features of one project were rejected at the first review, often for the same reasons (missing row in `docs/security.md`, long SQL lines, traceability, CI checks not run) | Reviews | Added to the implementer's delivery checklist; `format --check` lists lines over 100 characters in languages without a formatter |
| Specs were shared by hand among Codex, OpenCode and Antigravity | Session notes | `agent-team specs`: one copy per spec, no code, questions for the human at the end, never self-approved |
| `agent-team` forced one feature at a time during a migration, even if the human had decided otherwise | Same project | `propose` suggests 1; the approved number is respected |
| Skills installed before `skills.lock` existed block `init.sh` after upgrading | Upgrade on a copy | The upgrade says so, with the commands |

## Found while testing the fix

Without a manifest, the merge could take a template version that was too new as the
starting point; its new lines then looked like lines the user had deleted and were lost
silently. Missing lines now weigh more than extra ones, and a file that lacks more
than a quarter of the template's lines is treated as the project's own (conflict).

## Verification

- Tests extended: `hardening`, `guard`, `feature-gates`, `audit-deps`, `format`,
  `agent-team`. Both JSON engines (node and python3) give the same merge.
- Both real projects upgraded on copies; `./init.sh --harness-only` run afterwards.

## Not verified

- `agent-team specs` with real agents (simulated herdr and agents only).
- The full `./init.sh` (build and tests) of the real projects after upgrading.
