# 025 — Several features at once with herdr

## Goal

Detect herdr and the coding agents installed on the machine and, after one human
approval per project, share the approved features among them so a project is
finished sooner without giving up the harness gates.

## Design

- `scripts/agent-team`: `doctor`, `propose`, `plan`, `run`, `status`, `start`,
  `review`, `fix`, `integrate`, `stop`. `run` is the whole loop and can be resumed:
  its state is in `.agent-team/` (ignored by git).
- One worktree per feature (`equipo/<feature>`), so "one feature in progress" still
  holds in every working copy.
- One agent implements, a different one reviews. Integration merges the base into the
  copy, runs the full `./init.sh` there and only then moves the base. Never pushes.
- `feature_list.json` accepts `depends_on` (validated: names, cycles). Features that
  share `files_affected`, or do not declare them, never run together.
- Skill `harness-agent-team` for the leader; `.claude/agent-team.md` is the approval.

## Found by testing with real herdr and agents

| Finding | Decision |
|---|---|
| Text typed into Codex landed in its list of old sessions and nearly resumed one from another project | The script never types into an agent: the task is a launch argument and a file |
| herdr reported "done" 0.6 s after sending a task | Done means the report is in a commit and the copy is clean |
| With a task as argument, `agent start` ends in `timeout` although the agent is working | What counts is whether the agent is in its pane |
| Codex's update notice runs a downloaded script by default | Notice turned off for these runs |
| Codex's sandbox cannot write to `.git` in a worktree, not even with `--add-dir` | `--approve-for-me`: still sandboxed, exceptions reviewed |
| OpenCode failed to start once ("Model unavailable") and herdr showed it as a question | Startup errors with nothing to lose are retried |
| Claude and Codex ask once to trust the repository; worktrees inherit it | The human answers; nothing accepts it for them |

## Verification

- `tests/agent-team-test.sh`: simulated herdr and agents, real worktrees, commits and
  `init.sh`. Covers rejection, dependencies, conflicts, tests that fail only after
  merging, stalled and blocked agents, a reviewer that edits code, and resuming.
- Real run with herdr 0.9.5 and OpenCode: see "Result".

## Result

Three features in a new project: `suma` and `resta` at the same time, `calcular`
(depends on both) afterwards. All implemented with one commit per requirement,
reviewed in a separate session and merged: 12 tests green, 3/3 done, main clean, no
leftover worktrees or branches. About 10 minutes with two script defects found and
fixed in between; the second run resumed the first one without repeating work.

## Not verified

Claude and Codex inside herdr for a whole feature (they need the human to accept the
folder first; both were checked in non-interactive mode), Antigravity, macOS.
