# 011 — Detect the stack and propose reviewed skills for it

## Problem

`apply-template.sh` only took the stack as free text, and `find-skills` was
only used on demand. Nothing connected the project's real stack to the skills
installed for it, and nothing noticed when the stack changed.

## Change

- `template/scripts/detect-stack`: deterministic, offline detection from
  manifests (depth ≤ 3, excludes `node_modules/`, `.claude/`, build output).
  Modes: `--report`, `--tags`, `--summary`, `--fingerprint`. The fingerprint
  hashes the set of technologies, so version bumps don't trigger it.
- `template/.claude/skills/harness-stack-skills/`: phase 1 detects, searches
  (official vendor → trusted sources → skills.sh → `npx skills find`), reviews
  each candidate's SKILL.md and scripts (quality, security, harness
  compatibility, overlap, license), caps the proposal (2/tech, 8/run), and
  writes `.claude/stack-profile.md` with checkboxes, then stops. Phase 2
  installs only what the human ticked and records installed/rejected skills.
- `template/init.sh`: requires `scripts/detect-stack`; warns (never fails)
  when there is no profile, the stack changed, or a proposal awaits approval.
- `apply-template.sh`: uses the detected stack when `[stack]` is omitted and
  prints step 6.
- Docs: `AGENTS.md` (map + hard rule on third-party skills/MCP), `leader.md`
  (startup step), skills catalog (+ `harness` track), `README.md`.

## Verification

`bash tests/run.sh` — new `tests/detect-stack-test.sh` covers Node monorepo,
Python (PEP 621 + Poetry + requirements, description text ignored), Go, Ruby,
PHP, empty project, fingerprint stability, usage errors, installer
auto-detection and the four `init.sh` profile states.

## Not done

- No `npx skills find` call is exercised by tests (network, interactive CLI).
- BSD sed / macOS and ShellCheck: run in CI only.

## Extension — cross-cutting needs and vulnerability patching

- `harness-stack-skills` also searches per need: testing, deploy, security,
  vulnerabilities, and SEO **only when `exposure: public`**. Exposure
  (`public | internal | unknown`) is asked once and stored in the profile; it
  also shifts security priorities. Non-skill tools (dependabot/renovate,
  `AUDIT_CMD`, gitleaks, semgrep) go in a separate "Herramientas propuestas"
  section. Budget raised to 12 per run (8 for stack).
- `detect-stack` gains `security` (dependabot, renovate, semgrep, gitleaks,
  snyk, bandit, pip-audit, eslint-plugin-security) and `seo` (robots.txt,
  sitemap, next-seo) categories, so existing tooling isn't re-proposed.
- `template/scripts/audit-deps`: one native auditor per lockfile (npm, pnpm,
  yarn classic/berry, bun, pip-audit, govulncheck, cargo audit, bundle-audit,
  composer audit), osv-scanner fallback, `AUDIT_LEVEL`, `--list`, `--strict`.
- `init.config.sh` gets an `AUDIT_CMD` slot (empty by default: needs network);
  `init.sh` runs it only in full mode and blocks on findings.
- New skill `security-vuln-patch`: triage table, decision table (patch/minor →
  implementer + reviewer as a bug; major → `pending` feature with spec; no fix →
  human decides, accepted risks dated in `docs/security.md`), implementer rules
  (minimal bump, no `audit fix --force`, overrides for transitive deps,
  manifest + lockfile in one commit), reviewer checks lockfile diff.
- `leader.md` escalation table: new row for dependency vulnerabilities.
- Tests: `tests/audit-deps-test.sh` uses fake auditors on PATH (no network).
  Real auditor CLIs and their exact flags have not been executed here.
