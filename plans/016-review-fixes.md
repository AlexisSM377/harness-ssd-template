# 016 — Fixes from the code review of plans 011–015

`/code-review high` over the uncommitted work found 8 issues; all 8 were
confirmed against the code and fixed. Each fix has a test, and each test was
checked to fail with the fix reverted (fix 8 is configuration).

| # | Issue | Fix | Test |
|---|---|---|---|
| 1 | Skill approval bypass: `skills-lock adopt`/`add-local`, `./scripts/skills-lock`, `pnpm dlx`/`bunx`/`yarn dlx skills add` matched no rule | `ask` on every direct invocation form of `scripts/skills-lock` (covers future subcommands; init.sh still verifies without asking); `deny` skills installs via npx -y, pnpm dlx, bunx, yarn dlx; AGENTS rule | hardening |
| 2 | Accepted risks in docs/security.md never unblocked the audit | `audit-deps` extracts advisory IDs (CVE, GHSA, PYSEC, RUSTSEC, GO, PKSA; case-insensitive) from a failing auditor and passes only if all are accepted with an unexpired `revisar:`; unaccepted IDs are listed; no IDs → fail. Tool-native ignore flags were not used: they differ per tool, some have none (govulncheck, yarn v1) and `pnpm audit --ignore` writes config | audit-deps |
| 3 | `--upgrade` mid-feature made init.sh fail (new docs/stack.md is `pending`) | When `--upgrade` creates docs/stack.md and a feature is in_progress, it records `exenta: <feature>`; init.sh warns for that feature only | stack-advisor |
| 4 | Secrets check failed on `.env.template`/`.sample`/`.dist`/`.defaults` and `*.pub` | Allowlist those, `SECRETS_ALLOW` for framework conventions; .gitignore un-ignores templates and `*.pub` | hardening |
| 5 | Auditors inherited the plan heredoc as stdin and could swallow the rest | `eval "$cmd" </dev/null` | audit-deps |
| 6 | `AUDIT_LEVEL` in init.config.sh never reached audit-deps | audit-deps reads env > init.config.sh > high (also fixes the weekly CI job); init.sh exports it for custom `AUDIT_CMD` | audit-deps |
| 7 | `--upgrade` restored files the project deleted on purpose (and re-registered removed skills) | Missing file that the manifest lists → `BORRADO`, recorded with hash `-`, skill not re-added to skills.lock; restore by deleting its manifest line | hardening |
| 8 | `.env` protection covered only root names via Read | `./**/` patterns, `.env.staging`/`.prod`/`.dev`, `cat`/`head`/`tail`/`less .env` denied; limits documented | hardening (config) |

Also caught by the new tests while fixing: the ID filter first missed a
lowercase `ghsa-` prefix in advisory URLs.
