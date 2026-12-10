# 020 — Missing tools: tell what to install, how, and install it

## Goal

When something the harness or the project needs is missing, say what it is,
why it is needed and how to install it on the current OS, and install it on
request. When admin rights are needed, the operating system asks the human
(password window on Linux and macOS, UAC Yes/No on Windows); the agent never
sees or types the password.

## Change

- `template/scripts/setup-tools`:
  - Collects needs: git; node or python3 (hooks parse JSON); bubblewrap and
    socat when the Claude Code sandbox is enabled on Linux (not in CI);
    `REQUIRED_TOOLS`; pnpm if `package.json`; uv if `uv.lock`; the formatter
    of every language present (`scripts/format --missing`). oxfmt without
    `package.json` is only a note (no Node project is created for it).
  - Default: list with reason and the install command for this OS.
    `--summary`: OK/AVISO lines for init.sh. `--install [ids]`: installs.
  - Install order per tool: project/user level first (`pnpm add -D`,
    `uv add --dev`, `uv tool install`, `pipx`, `rustup component add`,
    composer, bundle), then the system package manager (apt, dnf, pacman,
    zypper, apk, brew, winget), then other managers (corepack, npm -g, go
    install, cargo install, dotnet tool). Never `curl | sh`: manual hint.
  - System packages are installed in one batch, so one password prompt.
    apt: `install || (update && install)` in the same elevated call.
  - Elevation: root → direct; Linux → pkexec when a display exists (126 =
    dismissed, reported), else `sudo -n`, else `sudo` on a tty, else the exact
    command to run (`! sudo …` in Claude Code); macOS → osascript
    `with administrator privileges` (Homebrew itself needs none); Windows →
    one `Start-Process -Verb RunAs` PowerShell running all winget installs
    (`-EncodedCommand`, UTF-16LE base64), so one UAC prompt.
  - Verifies each tool afterwards; explains PATH issues (new terminal on
    Windows, ~/.local/bin, ~/go/bin, ~/.cargo/bin).
  - The plan list is read through fd 3 so sudo/apt reading stdin cannot eat it.
- `init.sh`: the sandbox check moved into `setup-tools --summary` (same
  messages) and also reports other missing tools; `REQUIRED_TOOLS` failures
  point to setup-tools; requires `scripts/setup-tools`.
- `scripts/format`: hints and the hook point to `setup-tools --install`
  (the agent installs it, the OS asks for the password); projects without
  Node get "format it yourself" instead of an oxfmt hint; `--missing` mode;
  ruff/black from `.venv/bin`. Classification no longer forks per file
  (3000 files: 8.3 s → 0.47 s), since init.sh now runs it at every start.
- Settings: `bash scripts/setup-tools --install` runs outside the sandbox
  (network, setuid). AGENTS.md rule (install with setup-tools, warn the human
  before the window, never ask for the password in chat or use sudo).
  Skill `harness-code-format` §3, stack advisor, README section.

## Verification

- `tests/setup-tools-test.sh` with an isolated PATH (symlinked core utils
  only) and fake apt-get/pkexec/sudo/brew/winget/powershell.exe/pnpm/uv:
  listing and reasons, summary, install batching (one pkexec), project-level
  installs, stale apt lists, dismissed password window, no display and no
  tty, uv projects, no package.json, unknown REQUIRED_TOOLS, CI, macOS
  (brew, no password), Windows (RunAs, decoded EncodedCommand contains the
  winget command, "open a new terminal"), no `curl | sh`.
- `tests/format-test.sh`: new hint texts and the no-Node hook message.
- Real run on Debian 13 (X11, polkit-gnome agent): see STATUS / final report.

## Not verified

macOS and Windows for real (osascript and UAC paths are only exercised with
fakes); dnf, pacman, zypper and apk package names come from their repos'
documentation, not from a run.
