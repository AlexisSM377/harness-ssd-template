# 024 — Audit by running it for real

## Goal

Check the harness the way a user meets it (real Claude Code, real Bash 3.2, the CI
lint, a Windows-style clone, upgrades with local changes) and fix what breaks.
An independent review covered the code and documents of plans 022 and 023.

## Found and fixed

| Area | Defect | Fix |
|---|---|---|
| Agents | `spec_author`, `explorer`, `implementer` and `reviewer` had no frontmatter, so **Claude Code never registered them** (since the first commit): they could not be launched by name | `name`, `description` and `disallowedTools` in the four files. `leader.md` stays without it: it is the main session's role |
| Agents | Per the docs, subagents also receive `CLAUDE.md`, which said "always the leader, never implement" | The role is now limited to the main session |
| Agents | The leader asked the explorer for an interface audit its own file did not allow | Audit section in `explorer.md` |
| Upgrade | A third-party skill edited and accepted with `relock` got the template's hash back: `init.sh` failed | Kept files keep their lock entry |
| Upgrade | A file dropped by a new revision of a bundled skill stayed and broke its hash | Deleted if untouched |
| Windows | With `core.autocrlf=true`, `init.sh` could not start | `template/.gitattributes` (LF for harness files) |
| Maps | `render` overwrote a published flow diagram with the same name | Name check in the three commands, by exact name |
| Maps | A failed capture had already published the HTML, and `status` said it was fine | Capture first, then publish |
| Maps | Sources with spaces were split in two | Rejected with a clear message |
| Spanish checker | Let through `SI, HAY HORA`, `¿A que hora?`, `Reunion`, common UI English; blocked "Date de alta", "Correo [opcional]" | Rules extended; `palabras-admitidas` for correct Spanish that looks wrong |
| Tailwind v4 | Scans `.claude/` and generates unused classes (14 KB instead of 5 KB in a minimal project) | `stack-check` TW001, with the exact line to add |
| Stack detection | A script `"bootstrap": "yarn"` counted as Bootstrap; Next.js + Tamagui counted as mobile | Only versions count; mobile needs a native app |
| C9 | Projects older than `ui_library` could never pass | N/A, and the skill says how to add §5.1 |
| Guard | Asked for confirmation just to read `report_issue.py` | Only when it runs |
| CI | ShellCheck failed (SC1112) | Fixed |

Each one has a regression test, except the wording of documents.

## Verification

- ShellCheck 0.11 with the CI command: clean.
- All tests on Bash 5.2 and on Bash 3.2.57 (container), with GNU and BusyBox tools.
- Claude Code 2.1.348, new project: 14 skills and 4 agents loaded; the implementer
  states its role and asks for the approved spec; the reviewer has no `Edit` or `Agent`.
  The implementer said it could not see `CLAUDE.md`, against what the docs say; the
  exception added there is right in both cases.

## Not verified

macOS (BSD tools), a full feature from idea to close with real agents, Playwright
with the real library.
