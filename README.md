# SHCFG — Loki's shell configuration

A modular Zsh setup with a small, readable Git wrapper. Nano is the default editor.

## Install

```sh
git clone https://github.com/UnExplainableFish52/pvtcfg.git
bash pvtcfg/install.sh
```

Run the installer by its path from any working directory, or download it alone:

```sh
curl -fL https://raw.githubusercontent.com/UnExplainableFish52/pvtcfg/main/install.sh -o install.sh
bash install.sh
```

Run the installer as your normal Linux user. It authenticates with sudo before
opening the dashboard. Package installation and the login-shell change use
that authorization. Git, backups, validation and deployment run as the target
user. Starting with `sudo bash install.sh` selects the original sudo caller
and uses the privileges already granted by sudo.
In a root container, a direct root invocation targets the container's root account.

The default run checks ten tool capabilities, four shell components, the
configuration checkout, dotfiles and the account's login shell. It installs
missing tools, backs up replaced files, verifies deployed links and sets Zsh
as the login shell. Run `exec zsh` in your current terminal to load the result.
The dashboard opens with the local start time and a System Information panel
showing the distro, kernel version, uptime, CPU, available and total RAM, and a
local IP address when available. It reads the IP from the machine's network
interfaces.

For Powerlevel10k icons, choose **Hack Nerd Font Mono** in your terminal profile.
On a local Linux terminal, the installer suggests this font if Fontconfig is
available and reports no installed Hack Nerd Font. The font and the terminal
profile are managed separately from the shell configuration.

| Option | Behavior |
| --- | --- |
| `--preview` | Show a sample dashboard without installation or authentication |
| `--safe` | Review each proposed package group, component installation, checkout, deployment and shell change. Type `y` to approve. Enter, EOF or `n` declines. |
| `--no-chsh` | Keep the account's current login shell |
| `--skip-deps` | Deploy using previously installed tools, themes and plugins |
| `--verbose` | Stream command diagnostics and keep the private log |
| `--yes` | Accepted for compatibility with existing automatic installations |

The progress percentage counts resolved stages, including unchanged and skipped
work. The summary counts stages that needed no changes separately from stages
that were skipped. Interactive terminals show elapsed seconds per stage.
Redirected output, `TERM=dumb`, `NO_COLOR`, and `--plain` use status lines.
Detailed command output is saved under `~/.local/state/zshcfg/install-*.log`. An explicit sudo run copies
the private log to the target user's directory at exit. Failures show the stage,
exit code, recent diagnostics and log location. A declined deployment also skips
the login-shell change.

Debian, Ubuntu and Kali use their configured APT repositories. Zsh, Git, curl,
Nano and Python with venv support are required. The installer checks APT
candidates for fzf, ripgrep, bat and eza. If an enhancement is unavailable,
the summary identifies it and shell setup continues. For example, Debian's
`batcat` satisfies the bat check, and the ordinary `ls` aliases work on
Bookworm without eza. Existing installations are retained. The installer also
has package-manager paths for Arch (`pacman`), Fedora (`dnf`), openSUSE (`zypper`),
and Alpine (`apk`).

## Installed layout and backups

The permanent checkout is `~/.local/share/zshcfg/repo`. These are individual links:

| Installed file | File in the checkout |
| --- | --- |
| `~/.zshrc` | `.zshrc` |
| `~/.p10k.zsh` | `.p10k.zsh` |
| `~/.nanorc` | `.nanorc` |
| `~/.zsh_config/{env,options,aliases,functions,keybinds}.zsh` | `zsh/` modules |
| `~/.local/bin/zshcfg` | `bin/zshcfg` |

Before replacement, old files get adjacent backups such as
`~/.zshrc.bak.2026-10-15_14-54-13-1234`. The final component is the process ID
so separate runs within one second do not collide. Existing symlink contents are
copied into a standalone backup so future updates cannot change that backup.
If activation fails partway through, the installer restores replaced files.
Reinstalling already-correct links does not create redundant backups.

`~/.zsh_config/local.zsh` remains a regular machine-local override, is loaded last,
and is never overwritten or automatically published. Put private values there.
The blank template is `zsh/local.example.zsh`. Existing unknown modules are kept.
Do not put secrets into tracked modules: these are intended for the remote repo.

Editing an installed linked file edits its tracked source directly. Keep the
permanent checkout in place. Re-running installation retains it; updating is an
explicit `zshcfg pull`. Installation from a Git clone requires committed files so
the permanent clone contains the version you intended. A standalone installer or
ZIP without Git history obtains the configured remote branch instead.

## Editing the configuration

After installation, the permanent source checkout lives at
`~/.local/share/zshcfg/repo`. Installed config paths link into that checkout,
so edits to the installed files update their tracked sources directly:

| Setting | Installed file | Source inside the checkout |
| --- | --- | --- |
| Command shortcuts | `~/.zsh_config/aliases.zsh` | `zsh/aliases.zsh` |
| Navigation and helper functions | `~/.zsh_config/functions.zsh` | `zsh/functions.zsh` |
| Environment variables and editor defaults | `~/.zsh_config/env.zsh` | `zsh/env.zsh` |
| History and shell options | `~/.zsh_config/options.zsh` | `zsh/options.zsh` |
| Keyboard bindings | `~/.zsh_config/keybinds.zsh` | `zsh/keybinds.zsh` |
| Prompt appearance | `~/.p10k.zsh` | `.p10k.zsh` |
| Nano settings | `~/.nanorc` | `.nanorc` |
| Startup and plugin loading | `~/.zshrc` | `.zshrc` |
| Private or machine-specific settings | `~/.zsh_config/local.zsh` | Local file, excluded from Git |

For example, edit the aliases:

```sh
nano ~/.zsh_config/aliases.zsh
```

In Nano, save with **Ctrl+O**, press **Enter** to confirm the filename, then
exit with **Ctrl+X**. Reload the shell and publish the change:

```sh
exec zsh
shcfgpush
```

`shcfgpush` asks for a commit message, commits the managed config changes, and
pushes them to the remote. Git author identity and GitHub authentication need
to be configured on the machine. On another installed machine, download the
change and reload:

```sh
shcfgpull && exec zsh
```

Keep the permanent checkout in place because the installed files link to it.
Edit that checkout through these links. For secrets, local paths, or settings
that should stay on one machine, use
`nano ~/.zsh_config/local.zsh`; that file loads last and is never published by
`shcfgpush`.

## Daily tools

| Command | Behavior |
| --- | --- |
| `nano FILE` | Nano, with line numbers enabled by the generic `.nanorc` |
| `cat FILE` | `bat --style=numbers --paging=never`; uses `batcat` where that is the installed name |
| `ls` | `eza --group-directories-first` |
| `ll`, `lla` | Detailed listings, including hidden entries |
| `grep` | `rg` (ripgrep syntax/behavior, not full grep compatibility) |
| Ctrl+R | Custom fzf command-history picker |
| Ctrl+T / Alt+C | File insertion / directory picker when the distro's fzf integration scripts exist |

Nano is both `EDITOR` and `VISUAL`. Replace `.nanorc` with your own settings later.
`vi` and `vim` are no longer redirected to Neovim. If optional tools are absent
(e.g. when you explicitly skip dependency installation), the replacements fall
back to the original tools. Use `command cat`, `command ls`, or `command grep`
when you specifically need their original behavior.

## ZshCFG commands

| Command | Action |
| --- | --- |
| `shcfg` | Short form of `zshcfg`; accepts the same subcommands |
| `shcfghelp`, `shcfg cmd`, `shcfg cmds`, `shcfg commands` | Full shell command reference, including aliases, functions and key bindings; also accepts the `zshcfg` prefix |
| `unexp`, `unexp NAME` | Browse learning topics or reveal an active shortcut and its underlying commands |
| `shcfg unexp NAME` | Read a repository reference lesson through the configuration CLI |
| `zshcfg v`, `zshcfg V`, `zshcfg version`, `zshcfg --version` | Show version and local modification status |
| `shcfgcheck`, `chkv`, `zshcfg chkv`, `zshcfg check` | Fetch upstream information and report commit counts and remote version |
| `shcfgpull`, `zshcfg pull` | Update a clean checkout with a fast-forward; never merge/rebase/discard edits |
| `shcfgpush`, `zshcfg push`, `zshcfg publish` | Show changed files, ask for a commit message, commit managed changes together, then push |
| `shcfgpush -m "MESSAGE"` | Publish with a message supplied directly |
| `zshcfg push force`, `zshcfg publish force` | Explicit force-with-lease push |
| `shcfg`, `shcfg help`, `shcfg -h`, `shcfg --help` | Display the grouped CLI menu; also accepts the `zshcfg` prefix |

Help opens with the colorful **Wake Up Neo!** ASCII banner in interactive
terminals at least 80 columns wide, followed by Explore, Sync and Shortcuts.
Narrow terminals use a compact title. Redirected output, `NO_COLOR` and
`TERM=dumb` use plain text. Use `shcfg cmd` for the full reference and
`shcfg unexp NAME` to learn what a shortcut does.

These commands always operate on their own checkout, not the repository you happen
to be standing in. `check` offers a pull when only the remote is ahead and the
checkout is clean. A failed fetch reports remote status as unknown. Diverged
histories and dirty pulls stop with guidance to use ordinary Git. No automatic
integration workspace, merge, rebase or force-pull is involved.

Publishing stages only `VERSION`, `.zshrc`, `.nanorc`, `.p10k.zsh`, `zsh/`, `bin/`,
`install.sh`, `.gitignore`, and `.gitattributes`, excluding `zsh/local.zsh`. Unrelated files already
staged cause it to stop. README, tests and images can be committed with ordinary
Git. Git's author identity, authentication and repository permissions must already
be configured. Errors retain the original Git output and a nonzero exit status;
a failed push leaves your local commit saved. `0` means success. Unknown commands
use exit code `2`; ordinary workflow refusals use `1`.

For example, after installation:

```sh
nano ~/.zsh_config/aliases.zsh
shcfgpush
# Commit message (leave blank to cancel): Add project navigation alias
```

The linked files already belong to the permanent checkout, so the shortcut works
from any directory. Added, modified and deleted managed files go into one commit;
unchanged files need no new changes. Blank/whitespace input or end-of-input cancels
before staging or changing VERSION. For scripts, use `shcfgpush -m "Your message"`.
With no new managed changes, publishing pushes existing local commits without
asking for another message, including a retry after a failed push.

On a second machine, clone this repository and run `bash pvtcfg/install.sh` to
install the saved configuration. Later, run `shcfgpull` to import updates, then
open a new terminal or run `exec zsh` to load them. Pulling preserves local edits
by refusing a dirty checkout, and stops if histories have diverged. It does not
run automatically at startup. Your existing Git authentication and permissions
are used for both uploading and downloading.

`.gitattributes` enforces LF line endings for text, including shell scripts, even
when the checkout is on Windows. Images remain binary.

Force publishing requires a prior `zshcfg check`. It uses the exact remote commit
observed during that check as its lease, so an intervening remote change rejects
the push. It saves local and checked remote histories under
`zshcfg-backup/local-*` and `zshcfg-backup/remote-*` branches. **Force can remove
remote-only commits from the active branch; it replaces history rather than
combining changes.** It never overrides authentication or branch protection.

### Version rules

`1.26.10.15.0` means major `1`, year `26`, month `10`, day `15`, status `0`.
`0` is stable and `1` is experimental. Changing managed files displays today's
date and `.1` when the new content is observed. The displayed date is cached in
`~/.local/state/zshcfg`, outside Git, and remains fixed until another edit is
observed. Checking a version does not dirty the VERSION file.

Publishing writes the displayed version into `VERSION` before committing, so `.1`
remains even after the checkout is clean. To mark a release stable, edit only
`VERSION` to the desired `.0` and publish. There is no mark-stable command.
Commit history, rather than the version label, determines ahead/behind/diverged.

## Existing personal shortcuts

### Reveal and learn a shortcut

`unexp` opens a small text menu in an interactive Zsh session. Enter a shortcut
name to see its active alias expansion or function body, followed by a reference
lesson where available. Enter a blank line to close the menu. With redirected
input/output it lists topics and exits without waiting for input.

```sh
unexp mkvenv
unexp gs
unexp tp
unexp --list
```

For example, `unexp mkvenv` shows the function and breaks the workflow down into
`python3 -m venv .venv`, `cd .venv`, and `source bin/activate`. It explains `-m`,
activation and `&&`, plus the alternative that keeps the current directory at the
project root. `unexp gs` reveals `git status -sb` and explains `-s` and `-b`.

Inspection reads definitions as text and never runs the requested shortcut.
Machine-local and plugin aliases/functions can also be inspected; they may not
have a reference lesson. Lessons describe repository defaults, while the active
definition reflects the current shell, including overrides. `shcfg unexp NAME`
reads only the reference lesson because an external CLI cannot inspect its
parent shell's active aliases and functions. `unexp --help` shows usage.

### Navigation and utilities

| Command | Destination / action |
| --- | --- |
| `..`, `...` | One / two directories up |
| `doc` | `~/Documents` |
| `cdpg`, `cdtemp` | `~/Documents/playground`, its `temp` folder (no clearing) |
| `cdsh` | `~/Documents/bash/shell` |
| `cdshc`, `cdshcfg`, `shell_config` | `~/.zsh_config` |
| `cd shell_config` | Named-directory fallback; use `shell_config` or `cd ~shell_config` to avoid a local-name collision |
| `TSH`, `tsh` | Clear and enter `~/Documents/shell/temp_session` in the current shell |
| `tp` | Destination menu |
| `tp c/p/t/i/d/n/b/s/h` | Codes / codes / temp / config / Downloads / notes / local bin / SSH / home |
| `tp TEXT`, `tp -s TEXT`, `tp -f` | Best substring match / list matches / fzf picker |
| `check_recent_files DIR` | Newest-first file list (GNU find) |
| `rand`, `random`, `rint` | Random integer: default 1–100, maximum, or two bounds |
| `mkvenv NAME`, `py3` | Create/activate a Python venv; Python 3 shortcut |

TSH takes no arguments. Each invocation removes prior contents, including hidden
files and subfolders, and keeps the workspace directory itself. It refuses
symlinked Documents/shell/temp_session path components. Links inside the workspace
are removed without following their targets. Contents remain until the next TSH
invocation; this does not clear history, provide a separate shell, or securely
erase files. The older `tp t` remains separate and asks before clearing its folder.
`tp` uses the XDG Documents location where configured; TSH uses literal Documents.

Run `shcfghelp` for the complete [command reference](bin/commands.txt), including
every repository-defined alias and public helper. Run `alias`, `functions NAME`,
and `bindkey` to inspect the active shell, including plugin and local additions.
General Git aliases cover status/log/diff, stage/commit, branches, fetch/pull/push,
stash, restore, rebase and merge helpers.
The existing `gaddconf` uses whitespace splitting, so stage conflict filenames
with spaces manually. Other retained settings include 50,000-entry shared history,
prefix search with Up/Down, Emacs keys, and the existing Powerlevel10k prompt.

## Validation and installer options

```sh
python3 tests/test_navigation.py
python3 tests/test_workflow.py
python3 tests/test_publish.py
python3 tests/test_installer_ui.py
python3 tests/test_unexp.py
```

The navigation tests cover TSH reset boundaries and tp behavior. Workflow tests
use real Git with local bare remotes and alternate homes, cover rollback,
reinstallation, standalone bootstrap, versions, normal/rejected/forced pushes,
clean/dirty/diverged pulls, aliases, and a real Nano PTY session. Additional checks
cover caller validation, sudo target selection, and real non-root file ownership
and Git access; these privilege checks require root and sudo. Package-manager
and dependency-clone calls are mocked; they do not download/install host packages.
These fixture tests do not test distro package availability, real GitHub authentication, a real
login-shell change, or the installed Powerlevel10k appearance.
The portable publish tests use real local Git remotes to check prompted messages,
cancellation, multi-file commits, private-file exclusion, rejected-push retries,
second-machine pulls, and LF checkouts. Only Zsh syntax validation is stubbed in
that portable suite; the Linux workflow suite exercises real Zsh.
The installer UI tests cover preview, confirmation, prompt visibility, output
capture, failure reporting, and configuration activation in isolated homes.
Edit `lib/ui.sh` for installer UI changes, then run
`bash tools/sync-installer-ui.sh` to regenerate the standalone installer. The
same command with `--check` detects a stale bundle. Portable activation
tests stub Zsh syntax validation; real Zsh checks remain in the Linux workflow suite.
The unexp tests cover lesson coverage, command explanations, CLI routing and literal
topic handling. Live alias/function inspection checks run when Zsh is installed;
otherwise those checks are reported as skipped.

Use `--preview` to display the interface without changes. `--no-color`, `--plain`,
`NO_COLOR`, and `TERM=dumb` select plain status lines. `--verbose` streams
command diagnostics with color and bold status text on supported terminals.

`ZSHCFG_HOME` selects an alternate target home for fixtures/staging without changing
HOME; account changes are disabled for alternate homes. `ZSHCFG_REMOTE` and
`ZSHCFG_BRANCH` select a fork/branch for standalone bootstrap. Git-backed source
installs keep the source checkout's branch and origin.

Upstream references: [Nano options](https://nano-editor.org/dist/latest/nanorc.5.html),
[bat](https://github.com/sharkdp/bat), [eza installation](https://github.com/eza-community/eza/blob/main/INSTALL.md),
[Git push / leases](https://git-scm.com/docs/git-push).
