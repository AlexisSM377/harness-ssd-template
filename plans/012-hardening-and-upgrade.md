# 012 — Secrets, pinned skills, agent permissions, C8, upgrades, project CI

Follow-up of 011, from a review of what was still missing.

| # | Problem | Change | Verified by |
|---|---|---|---|
| 1 | `init.sh` creates `.env` but the seeded `.gitignore` did not ignore it | `.gitignore` ignores `.env*` (except `.env.example`), keys and `*.harness-new`. `init.sh` fails if a secret is tracked by git or `.env` is not ignored | `hardening-test.sh` |
| 2 | Skills were reviewed at one commit but `npx skills add` installs the latest | `scripts/skills-lock`: install by full 40-hex SHA only, SHA-256 of the skill dir in `.claude/skills/skills.lock`; `verify` (run by `init.sh`) fails on unregistered, missing or modified skills. Bundled skills shipped pre-registered | `hardening-test.sh` (local git fixture: rejects branch, short SHA, unknown SHA; installs v1 not v2; tamper detection) |
| 3 | Rules for the agent only existed as prose | `.claude/settings.json`: `deny` reading real `.env*`/keys/`~/.ssh`/`~/.aws`, force push, `npx skills add/update`, `npm audit fix --force`; `ask` for push, hard reset, clean, rebase and `skills-lock` writes | JSON validity + rule presence. Claude Code's enforcement itself is not tested here |
| 4 | No security checkpoint | C8 in `CHECKPOINTS.md` + reviewer checklist; `docs/security.md` (exposure, external inputs, minimum controls, accepted risks with `revisar: YYYY-MM-DD`). `init.sh` warns on expired risks in `--harness-only` and fails in full mode | `hardening-test.sh`, `docs-consistency.sh` (C1–C8) |
| 5 | Existing projects could not receive template fixes | `apply-template.sh --upgrade [--dry-run]` with `.claude/harness-manifest.tsv`: three-way decision per file, `.harness-new` on conflict, project-owned files never touched, `skills.lock` merged, obsolete files reported. Rendering no longer uses `sed -i` | `hardening-test.sh` (simulated new template version, legacy project without manifest) |
| 6–7 | Gates only enforced when an agent runs `init.sh`; audits only on demand | `template/.github/workflows/harness.yml`: `./init.sh` on PR/push, weekly `audit-deps --strict` | Content assertions only; the workflow has not run on GitHub |
| 8 | ShellCheck not run locally | Ran ShellCheck (via `uvx shellcheck-py`): fixed SC1087 in `skills-lock` and a pre-existing SC1010 in `init.sh`; CI now also lints `template/init.sh` | Clean at `--severity=warning` |
| 9 | Only one multi-AI entry point | `template/GEMINI.md`: pointer to `AGENTS.md`, one-role-at-a-time guidance, no self-review | `hardening-test.sh` |

Not verified: macOS/BSD (CI only), real `npx skills`, real auditors, the
project workflow on GitHub, and whether every `settings.json` pattern matches
exactly as intended in the installed Claude Code version.
