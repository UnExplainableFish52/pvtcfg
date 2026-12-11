#!/usr/bin/env bash
# Install a permanent, Git-tracked Zsh configuration, with or without sudo.
# Download this file alone, or run it from a clone. The working directory is irrelevant.
set -euo pipefail

# BEGIN GENERATED UI
# Installer UI. This file is embedded in install.sh by tools/sync-installer-ui.sh.
UI_LABELS=('Packages' 'Oh My Zsh' 'Powerlevel10k' 'Autosuggestions' 'Syntax highlighting'
           'Configuration checkout' 'Back up and link dotfiles' 'Login shell')
UI_STATES=(pending pending pending pending pending pending pending pending)
UI_TIMES=(0 0 0 0 0 0 0 0)
UI_TOTAL=${#UI_LABELS[@]} UI_DONE=0 UI_SKIPPED=0 UI_WARNINGS=0 UI_FAILED=0
UI_INDEX=-1 UI_STARTED=0 UI_STEP_STARTED=0 UI_FRAME_HEIGHT=0
UI_ANIMATE=false UI_VERBOSE=false UI_UTF8=false UI_MIRROR=false
UI_SPINNER_PID='' UI_CURSOR_HIDDEN=false UI_PREVIEW_LINE='' UI_PREVIEW=false
UI_LOG='' UI_LAST_LINE='' UI_STAGE='Preflight' UI_WIDTH=80
UI_RESET='' UI_BOLD='' UI_CYAN='' UI_GREEN='' UI_YELLOW='' UI_RED='' UI_DIM=''

ui_setup() {
  local plain="$1" no_color="$2" preview="$3" columns="${COLUMNS:-}"
  local locale_name="${LC_ALL:-${LC_CTYPE:-${LANG:-}}}"
  UI_PREVIEW="$preview"
  UI_STARTED=$SECONDS
  case "$locale_name" in
    *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) UI_UTF8=true ;;
  esac
  if command -v tee >/dev/null 2>&1; then UI_MIRROR=true; fi
  if [[ ! -t 1 || "${TERM:-dumb}" == dumb || -n "${NO_COLOR+x}" ||
        "$plain" == true || "$no_color" == true || "$UI_VERBOSE" == true ]]; then
    return 0
  fi
  if [[ -z "$columns" ]] && command -v tput >/dev/null 2>&1; then
    columns="$(tput cols 2>/dev/null)" || columns=''
  fi
  if [[ "$columns" =~ ^[0-9]{1,4}$ ]] && (( 10#$columns >= 32 )); then
    UI_WIDTH=$((10#$columns))
    if (( UI_WIDTH > 80 )); then UI_WIDTH=80; fi
    UI_ANIMATE=true
    UI_RESET=$'\033[0m' UI_BOLD=$'\033[1m' UI_CYAN=$'\033[36m' UI_GREEN=$'\033[32m'
    UI_YELLOW=$'\033[33m' UI_RED=$'\033[31m' UI_DIM=$'\033[2m'
  fi
}

ui_header() {
  local key value title="dotfiles installer" metadata width system="${OSTYPE:-unknown}" separator='|'
  if [[ -r /etc/os-release ]]; then
    while IFS='=' read -r key value; do
      if [[ "$key" == PRETTY_NAME ]]; then
        value="${value#\"}" value="${value%\"}"
        system="$value"
        break
      fi
    done < /etc/os-release
  fi
  if [[ "$UI_UTF8" == true ]]; then separator='·'; fi
  if [[ "$UI_ANIMATE" == true ]]; then
    system="$(ui_clean "$system")"
    metadata=" $separator $system $separator ${HOSTTYPE:-unknown}"
    width=$((UI_WIDTH - ${#title} - 1))
    printf '%s%s%s%s%s%s\n' "$UI_BOLD$UI_CYAN" "$title" "$UI_RESET" \
      "$UI_DIM" "${metadata:0:width}" "$UI_RESET" >&3
  else
    printf 'dotfiles installer %s %s %s %s\n' "$separator" "$system" "$separator" "${HOSTTYPE:-unknown}" >&3
  fi
}

ui_prompt() { printf '%s [%s] ' "$1" "$2"; }
ui_target() { printf 'Target: %s\nExisting files receive dated backups before replacement.\n' "$1"; }
ui_notice() { printf '  %s\n' "$*"; }
ui_error() { printf 'zshcfg: %s\n' "$*" >&2; }
ui_help() {
  printf 'Usage: bash install.sh [--yes] [--skip-deps] [--no-chsh] [--no-color] [--plain] [--preview] [--verbose]\n'
  printf '%s\n' \
    '  --no-color  Disable ANSI styling (also respects NO_COLOR).' \
    '  --plain     Use line-by-line output.' \
    '  --preview   Show the interface without installing or changing files.' \
    '  --verbose   Stream command output and keep the install log.'
  printf 'Install target: %s (%s)\n' "$1" "$2"
  printf '%s\n' \
    'ZSHCFG_HOME selects an alternate home directory for isolated testing.' \
    'ZSHCFG_REMOTE / ZSHCFG_BRANCH select a fork or branch for standalone bootstrap.'
}

ui_open() {
  UI_LOG="$1"
  printf '%slog:%s %s%s%s\n\n' "$UI_CYAN" "$UI_RESET" \
    "$UI_DIM" "${UI_LOG:-(preview)}" "$UI_RESET" >&3
  if [[ -n "$UI_LOG" && "$UI_MIRROR" == false ]]; then
    printf 'zshcfg: tee unavailable; prompts will use the terminal directly.\n' >&5
  fi
}

ui_clean() {
  local text="$1" escape=$'\033' cr=$'\r' LC_ALL=C
  local ansi="$escape"'(\[[0-?]*[ -/]*[@-~]|\][^[:cntrl:]]*([[:cntrl:]]|$))'
  text="${text%"$cr"}"
  text="${text##*"$cr"}"
  while [[ "$text" =~ $ansi ]]; do text="${text/"${BASH_REMATCH[0]}"/}"; done
  printf '%s' "${text//[![:print:]]/?}"
}

ui_mark() {
  local state="$1" frame="${2:--}"
  UI_COLOR="$UI_RESET"
  if [[ "$UI_UTF8" == true ]]; then
    case "$state" in
      pending) UI_SYMBOL='·' ;; done) UI_SYMBOL='✔' ;; skipped) UI_SYMBOL='↷' ;;
      warning) UI_SYMBOL='!' ;; failed) UI_SYMBOL='✖' ;; running) UI_SYMBOL="$frame" ;;
    esac
  else
    case "$state" in
      pending) UI_SYMBOL='.' ;; done) UI_SYMBOL='+' ;; skipped) UI_SYMBOL='>' ;;
      warning) UI_SYMBOL='!' ;; failed) UI_SYMBOL='x' ;; running) UI_SYMBOL="$frame" ;;
    esac
  fi
  case "$state" in
    pending|skipped) UI_COLOR="$UI_DIM" ;;
    running) UI_COLOR="$UI_CYAN" ;;
    done) UI_COLOR="$UI_GREEN" ;;
    warning) UI_COLOR="$UI_YELLOW" ;;
    failed) UI_COLOR="$UI_RED" ;;
  esac
}

ui_line() {
  local index="$1" state="${UI_STATES[$1]}" frame="$2" elapsed="$3"
  local time='' label="${UI_LABELS[$1]}" width label_color=''
  ui_mark "$state" "$frame"
  if [[ "$state" != pending ]]; then time="${elapsed}s"; fi
  case "$state" in
    running) label_color="$UI_BOLD$UI_CYAN" ;;
    pending|skipped) label_color="$UI_DIM" ;;
    warning|failed) label_color="$UI_COLOR" ;;
  esac
  width=$((UI_WIDTH - 6 - ${#time}))
  printf -v UI_ROW '\r  %s%s%s %s%-*.*s%s %s%s%s\033[K\n' \
    "$UI_COLOR" "$UI_SYMBOL" "$UI_RESET" "$label_color" "$width" "$width" "$label" "$UI_RESET" \
    "$UI_DIM" "$time" "$UI_RESET"
}

ui_clear() {
  if (( UI_FRAME_HEIGHT > 0 )); then
    printf '\033[%dA\r\033[J' "$UI_FRAME_HEIGHT" >&3
    UI_FRAME_HEIGHT=0
  fi
}

ui_draw() {
  local frame="$1" detail="$2" line='' i elapsed screen='' move='' UI_ROW=''
  local resolved=$((UI_DONE + UI_SKIPPED + UI_WARNINGS))
  local width=$((UI_WIDTH - 16)) completed filled='' track='' progress_color="$UI_CYAN"
  completed=$((width * resolved / UI_TOTAL))
  if (( UI_FRAME_HEIGHT > 0 )); then printf -v move '\033[%dA' "$UI_FRAME_HEIGHT"; fi
  for ((i = 0; i < UI_TOTAL; i++)); do
    elapsed="${UI_TIMES[$i]}"
    if (( i == UI_INDEX )) && [[ "${UI_STATES[$i]}" == running ]]; then
      elapsed=$((SECONDS - UI_STEP_STARTED))
    fi
    ui_line "$i" "$frame" "$elapsed"
    screen+="$UI_ROW"
    if (( i == UI_INDEX )) && [[ "$detail" == true ]]; then
      if [[ "$UI_PREVIEW" == true ]]; then
        line="$UI_PREVIEW_LINE"
      elif [[ -s "$UI_LOG" ]]; then
        line="$(tail -n 1 -- "$UI_LOG" 2>/dev/null)" || line=''
        if [[ "$line" == "$UI_LAST_LINE" ]]; then line=''; fi
      fi
      if [[ -n "$line" ]]; then
        line="$(ui_clean "$line")"
        if [[ "$UI_UTF8" == true ]]; then
          printf -v UI_ROW '\r    %s└ %.*s%s\033[K\n' "$UI_DIM" "$((UI_WIDTH - 7))" "$line" "$UI_RESET"
        else
          printf -v UI_ROW '\r    %s> %.*s%s\033[K\n' "$UI_DIM" "$((UI_WIDTH - 7))" "$line" "$UI_RESET"
        fi
      else
        UI_ROW=$'\r\033[K\n'
      fi
      screen+="$UI_ROW"
    fi
  done
  for ((i = 0; i < width; i++)); do
    if (( i < completed )); then filled+='#'; else track+='.'; fi
  done
  if (( resolved == UI_TOTAL )); then progress_color="$UI_GREEN"; fi
  printf -v UI_ROW '\r  %s[%s%s%s%s%s]%s  %s%d/%d %3d%%%s\033[K\n' \
    "$UI_DIM" "$UI_RESET" "$progress_color" "$filled" "$UI_DIM" "$track" "$UI_RESET" \
    "$UI_BOLD$progress_color" "$resolved" "$UI_TOTAL" "$((100 * resolved / UI_TOTAL))" "$UI_RESET"
  printf '%s%s%s\033[J' "$move" "$screen" "$UI_ROW" >&3
  UI_FRAME_HEIGHT=$((UI_TOTAL + 1))
  if [[ "$detail" == true ]]; then UI_FRAME_HEIGHT=$((UI_FRAME_HEIGHT + 1)); fi
}

ui_spin() {
  local frames='|/-\' frame=1 stopping=false
  trap 'stopping=true' TERM
  while [[ "$stopping" == false ]] && sleep 0.15; do
    if [[ "$stopping" == true ]]; then break; fi
    ui_draw "${frames:frame:1}" true
    frame=$(((frame + 1) % 4))
  done
}

ui_stop() {
  if [[ -n "$UI_SPINNER_PID" ]]; then
    kill "$UI_SPINNER_PID" 2>/dev/null || true
    wait "$UI_SPINNER_PID" 2>/dev/null || true
    UI_SPINNER_PID=''
  fi
  if [[ "$UI_CURSOR_HIDDEN" == true ]]; then
    printf '\033[?25h' >&3
    UI_CURSOR_HIDDEN=false
  fi
}

ui_begin() {
  UI_INDEX="$1" UI_STAGE="${UI_LABELS[$1]}" UI_STEP_STARTED=$SECONDS
  UI_STATES[$UI_INDEX]=running
  if [[ "$UI_ANIMATE" == true && "$2" == animate ]]; then
    UI_LAST_LINE=''
    if [[ -s "$UI_LOG" ]]; then UI_LAST_LINE="$(tail -n 1 -- "$UI_LOG" 2>/dev/null)" || UI_LAST_LINE=''; fi
    printf '\033[?25l' >&3
    UI_CURSOR_HIDDEN=true
    ui_draw '|' true
    ui_spin </dev/null &
    UI_SPINNER_PID=$!
  elif [[ "$UI_ANIMATE" == true ]]; then
    ui_draw '-' false
  else
    printf '  running  %s\n' "$UI_STAGE" >&3
  fi
}

ui_handoff() {
  ui_stop
  if (( UI_FRAME_HEIGHT > 0 )); then
    ui_clear
    printf '  running  %s\n' "$UI_STAGE" >&3
  fi
}

ui_end() {
  local state="$1" elapsed=$((SECONDS - UI_STEP_STARTED))
  ui_stop
  UI_STATES[$UI_INDEX]="$state" UI_TIMES[$UI_INDEX]="$elapsed"
  case "$state" in
    done) UI_DONE=$((UI_DONE + 1)) ;;
    skipped) UI_SKIPPED=$((UI_SKIPPED + 1)) ;;
    warning) UI_WARNINGS=$((UI_WARNINGS + 1)) ;;
    failed) UI_FAILED=$((UI_FAILED + 1)) ;;
  esac
  if [[ "$UI_ANIMATE" == true ]]; then
    ui_draw '-' false
  else
    printf '  %-8s %s (%ss)\n' "$state" "$UI_STAGE" "$elapsed" >&3
  fi
  if [[ -n "$UI_LOG" && "$state" != failed ]]; then
    printf '\n%s: %s (%ss)\n' "$UI_STAGE" "$state" "$elapsed" >> "$UI_LOG" || true
  fi
  UI_INDEX=-1
}

ui_skip() {
  UI_INDEX="$1" UI_STAGE="${UI_LABELS[$1]}" UI_STEP_STARTED=$SECONDS
  ui_end skipped
}

ui_external() {
  local mode="$1"
  local -a result
  shift
  if [[ "$mode" == prompt ]]; then ui_handoff; fi
  if [[ "$mode" == prompt || "$UI_VERBOSE" == true ]]; then
    if [[ "$UI_MIRROR" == true ]]; then
      # Only an external command goes in the pipeline. Drain tee before redrawing.
      if "$@" 2>&1 | tee -a -- "$UI_LOG" >&3; then
        result=("${PIPESTATUS[@]}")
      else
        result=("${PIPESTATUS[@]}")
      fi
      if (( result[1] != 0 )); then printf 'zshcfg: Could not mirror command output to %s\n' "$UI_LOG" >&5; fi
      return "${result[0]}"
    elif [[ "$mode" == prompt ]]; then
      "$@" >&3 2>&5
      return
    fi
  fi
  "$@"
}

ui_report_failure() {
  local status="$1"
  if (( UI_FAILED == 0 )); then UI_FAILED=1; fi
  printf 'zshcfg: Failed during %s (exit %s)\n' "$UI_STAGE" "$status" >&5
  if [[ -n "$UI_LOG" ]]; then
    if [[ -s "$UI_LOG" ]]; then tail -n 20 -- "$UI_LOG" >&5 || true; fi
    printf 'log: %s\n' "$UI_LOG" >&5
  else
    printf 'log: unavailable\n' >&5
  fi
}

ui_summary() {
  local status="$1" path label='backups:' warning_color="$UI_DIM" failure_color="$UI_DIM"
  shift
  if (( UI_WARNINGS > 0 )); then warning_color="$UI_YELLOW"; fi
  if (( UI_FAILED > 0 )); then failure_color="$UI_RED"; fi
  printf '\n%sdone %d%s | %sskipped %d%s | %swarnings %d%s | %sfailed %d%s | %stotal %ss%s\n' \
    "$UI_GREEN" "$UI_DONE" "$UI_RESET" "$UI_DIM" "$UI_SKIPPED" "$UI_RESET" \
    "$warning_color" "$UI_WARNINGS" "$UI_RESET" "$failure_color" "$UI_FAILED" "$UI_RESET" \
    "$UI_CYAN" "$((SECONDS - UI_STARTED))" "$UI_RESET" >&3
  for path in "$@"; do
    if [[ -n "$path" && ( -e "$path" || -L "$path" ) ]]; then
      printf '%s %s\n' "$label" "$path" >&3
      label='        '
    fi
  done
  if [[ "$label" == backups: ]]; then printf 'backups: none\n' >&3; fi
  if [[ -n "$UI_LOG" ]]; then printf 'log: %s\n' "$UI_LOG" >&3; fi
  if [[ "$status" == 0 && "$UI_PREVIEW" == false ]]; then printf 'next: exec zsh\n' >&3; fi
  return 0
}

ui_preview() {
  local i mode
  ui_header
  printf 'Preview only (no changes).\n' >&3
  ui_open ''
  for ((i = 0; i < UI_TOTAL; i++)); do
    mode=static
    case "$i" in
      1) ui_skip "$i"; continue ;;
      5) mode=animate; UI_PREVIEW_LINE='Validating shell syntax' ;;
      6) mode=animate; UI_PREVIEW_LINE='Linking .zshrc' ;;
    esac
    ui_begin "$i" "$mode"
    if [[ "$UI_ANIMATE" == true && "$mode" == animate ]]; then sleep 0.65; fi
    case "$i" in
      7) ui_end warning ;;
      *) ui_end done ;;
    esac
  done
  ui_summary 0
}
# END GENERATED UI

fail() { ui_error "$*"; exit 1; }

declare -a INSTALLED=() BACKUPS=()
ACTIVATING=false
exec 3>&1 4<&0 5>&2

# Config activation is reversible. Dependencies and the checkout are kept on failure.
rollback() {
  local result=$? i
  ui_stop || true
  if (( result != 0 && UI_INDEX >= 0 )); then ui_end failed || true; fi
  if [[ "$ACTIVATING" == true ]]; then
    ui_error 'Activation failed; restoring replaced configuration files.' 2>&5
    set +e
    for (( i=${#INSTALLED[@]}-1; i>=0; i-- )); do
      as_user rm -f -- "${INSTALLED[i]}"
      if [[ -n "${BACKUPS[i]}" ]]; then as_user mv -- "${BACKUPS[i]}" "${INSTALLED[i]}"; fi
    done
  fi
  if (( result != 0 )); then
    ui_report_failure "$result" || true
    ui_summary "$result" ${BACKUPS[@]+"${BACKUPS[@]}"} || true
  fi
  exit "$result"
}
trap rollback EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# sudo may change HOME to /root. Resolve the original caller from the account
# database instead, and verify the UID before touching any configuration files.
INSTALL_USER="$(id -un)"
INSTALL_UID="$EUID"
INSTALL_HOME="$HOME"
INSTALL_SHELL="${SHELL:-}"
if (( EUID == 0 )) && [[ -n "${SUDO_USER:-}" ]]; then
  caller_record="$(getent passwd "$SUDO_USER")" || fail "Cannot resolve sudo caller: $SUDO_USER"
  IFS=: read -r INSTALL_USER _ INSTALL_UID _ _ INSTALL_HOME INSTALL_SHELL <<< "$caller_record"
  [[ "$INSTALL_UID" =~ ^[0-9]+$ && "$INSTALL_UID" == "${SUDO_UID:-}" ]] || fail 'Sudo caller name and UID do not match.'
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
CONFIG_HOME="${ZSHCFG_HOME:-$INSTALL_HOME}"
[[ "$CONFIG_HOME" == /* && "$CONFIG_HOME" != / ]] || { printf 'An absolute, non-root home path is required.\n' >&2; exit 1; }
REPO="$CONFIG_HOME/.local/share/zshcfg/repo"
REMOTE="${ZSHCFG_REMOTE:-https://github.com/UnExplainableFish52/pvtcfg.git}"
BRANCH="${ZSHCFG_BRANCH:-main}"
ASSUME_YES=false
SKIP_DEPS=false
NO_CHSH=false
STAMP="$(date +%Y-%m-%d_%H-%M-%S)-$$"
LOG_FILE=''
PLAIN=false PREVIEW=false NO_ANSI=false

confirm() {
  local answer
  ui_prompt "$1" "$2"
  if ! read -r answer; then
    printf '\n'
    return 1
  fi
  printf '\n'
  case "${answer%$'\r'}" in
    [yY]|[yY][eE][sS]) return 0 ;;
    '') [[ "$2" == Y/n ]] ;;
    *) return 1 ;;
  esac
}

show_install_prompt() {
  ui_target "$CONFIG_HOME"
  if [[ "$ASSUME_YES" != true ]]; then
    confirm 'Install and replace existing configuration files?' 'Y/n'
  fi
}

as_admin() {
  if (( EUID == 0 )); then
    ui_external prompt "$@"
  else
    # Authentication stays in the foreground, outside the captured stage output.
    ui_handoff
    sudo -v <&4 >&3 2>&5
    ui_external prompt sudo -n "$@"
  fi
}
as_user() {
  # Git, downloads, backups and links belong to the installing user, not root.
  if (( EUID == 0 && INSTALL_UID != 0 )); then
    sudo -H -u "$INSTALL_USER" -- "$@"
  else
    "$@"
  fi
}

# This route is only for external commands with diagnostic output, never
# commands whose stdout is used by the installer to make a decision.
as_user_output() {
  local mode="$1"
  shift
  if (( EUID == 0 && INSTALL_UID != 0 )); then
    ui_external prompt sudo -H -u "$INSTALL_USER" -- "$@"
  else
    ui_external "$mode" "$@"
  fi
}

for option in "$@"; do
  case "$option" in
    --yes) ASSUME_YES=true ;;
    --skip-deps) SKIP_DEPS=true ;;
    --no-chsh) NO_CHSH=true ;;
    --no-color) NO_ANSI=true ;;
    --plain) PLAIN=true ;;
    --preview) PREVIEW=true ;;
    --verbose) UI_VERBOSE=true ;;
    --help)
      ui_help "$INSTALL_USER" "$CONFIG_HOME"
      exit 0 ;;
    *) fail "Unknown option: $option" ;;
  esac
done
ui_setup "$PLAIN" "$NO_ANSI" "$PREVIEW"

if [[ "$PREVIEW" == true ]]; then
  trap ui_stop EXIT
  ui_preview
  exit 0
fi

install_packages() {
  local tool manager package
  local -a wanted=() packages=()
  local -a tools=(zsh git curl nano fzf rg bat eza python3)
  for tool in "${tools[@]}"; do
    if [[ "$tool" == bat ]] && command -v batcat >/dev/null 2>&1; then continue; fi
    command -v "$tool" >/dev/null 2>&1 || wanted+=("$tool")
  done
  if ! command -v python3 >/dev/null 2>&1 || ! python3 -c 'import venv, ensurepip' 2>/dev/null; then
    wanted+=(venv)
  fi
  if (( ${#wanted[@]} == 0 )); then
    ui_notice 'All required command-line tools are already available.'
    ui_end skipped
    return 0
  fi

  for manager in apt-get dnf pacman zypper apk; do
    command -v "$manager" >/dev/null 2>&1 && break
  done
  command -v "$manager" >/dev/null 2>&1 || fail "Install these missing tools manually, then rerun: ${wanted[*]}"
  for tool in "${wanted[@]}"; do
    package="$tool"
    case "$tool" in
      rg) package=ripgrep ;;
      python3) [[ "$manager" != pacman ]] || package=python ;;
      venv)
        case "$manager" in
          apt-get) package=python3-venv ;;
          pacman) package=python ;;
          *) package=python3 ;;
        esac ;;
    esac
    [[ " ${packages[*]} " == *" $package "* ]] || packages+=("$package")
  done
  ui_notice "Installing missing packages using $manager: ${packages[*]}"
  case "$manager" in
    apt-get) as_admin apt-get update; as_admin apt-get install -y "${packages[@]}" ;;
    dnf) as_admin dnf install -y "${packages[@]}" ;;
    pacman) as_admin pacman -S --needed --noconfirm "${packages[@]}" ;;
    zypper) as_admin zypper --non-interactive install "${packages[@]}" ;;
    apk) as_admin apk add "${packages[@]}" ;;
  esac
  for tool in "${tools[@]}"; do
    if [[ "$tool" == bat ]] && command -v batcat >/dev/null 2>&1; then continue; fi
    command -v "$tool" >/dev/null 2>&1 || fail "Missing after installation: $tool. Configuration has not been replaced."
  done
  ui_external quiet python3 -c 'import venv, ensurepip' || fail 'Python venv support is missing.'
  ui_end done
}

clone_dependency() {
  local index="$1" url="$2" destination="$3" expected="$4" outcome=skipped
  ui_begin "$index" static
  ui_notice "Shell component: ${destination##*/}"
  if [[ ! -e "$destination" ]]; then
    as_user_output quiet mkdir -p -- "$(dirname -- "$destination")"
    as_user_output prompt git clone --depth=1 "$url" "$destination"
    outcome=done
  fi
  [[ -f "$destination/$expected" ]] || fail "Incomplete dependency: $destination (expected $expected)."
  ui_end "$outcome"
}

install_dependencies() {
  ui_begin 0 static
  install_packages
  # Clone directly: the Oh My Zsh installer must not overwrite .zshrc first.
  clone_dependency 1 https://github.com/ohmyzsh/ohmyzsh.git "$CONFIG_HOME/.oh-my-zsh" oh-my-zsh.sh
  clone_dependency 2 https://github.com/romkatv/powerlevel10k.git "$CONFIG_HOME/.oh-my-zsh/custom/themes/powerlevel10k" powerlevel10k.zsh-theme
  clone_dependency 3 https://github.com/zsh-users/zsh-autosuggestions.git "$CONFIG_HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions" zsh-autosuggestions.plugin.zsh
  clone_dependency 4 https://github.com/zsh-users/zsh-syntax-highlighting.git "$CONFIG_HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting" zsh-syntax-highlighting.plugin.zsh
}

prepare_repo() {
  as_user_output quiet mkdir -p -- "$(dirname -- "$REPO")"
  [[ ! -L "$REPO" ]] || fail "The permanent checkout cannot be a symlink: $REPO"
  if [[ -e "$REPO" ]]; then
    [[ -d "$REPO/.git" ]] || fail "Existing path is not a normal Git checkout: $REPO"
    ui_notice 'Keeping the existing permanent checkout. Use zshcfg pull for updates.'
  elif [[ -f "$SCRIPT_DIR/.zshrc" && -f "$SCRIPT_DIR/bin/zshcfg" && -d "$SCRIPT_DIR/.git" ]]; then
    local source_status
    source_status="$(as_user git -C "$SCRIPT_DIR" status --porcelain)" || fail 'The installing user must be able to read the source Git checkout.'
    [[ -z "$source_status" ]] || fail 'The source checkout has uncommitted changes. Commit them before installing.'
    as_user_output prompt git clone --no-hardlinks "$SCRIPT_DIR" "$REPO"
    # A local clone should continue syncing with the original online remote.
    local source_remote source_branch
    source_remote="$(as_user git -C "$SCRIPT_DIR" remote get-url origin 2>/dev/null || printf '%s' "$REMOTE")"
    as_user_output quiet git -C "$REPO" remote set-url origin "$source_remote"
    source_branch="$(as_user git -C "$REPO" symbolic-ref --short HEAD)"
    as_user_output quiet git -C "$REPO" config "branch.$source_branch.remote" origin
    as_user_output quiet git -C "$REPO" config "branch.$source_branch.merge" "refs/heads/$source_branch"
  else
    as_user_output prompt git clone --branch "$BRANCH" "$REMOTE" "$REPO"
  fi
  [[ -f "$REPO/bin/zshcfg" && -f "$REPO/.zshrc" && -f "$REPO/VERSION" && -d "$REPO/zsh" ]] || fail 'The selected remote does not contain the new zshcfg layout. Select the implementation branch until it is merged.'
  ui_notice 'Validating shell syntax'
  ui_external quiet bash -n "$REPO/install.sh"
  ui_external quiet bash -n "$REPO/bin/zshcfg"
  local file
  for file in "$REPO/.zshrc" "$REPO/.p10k.zsh" "$REPO"/zsh/*.zsh; do ui_external quiet zsh -n "$file"; done
  [[ -f "$REPO/.nanorc" ]] || fail 'The checkout is missing .nanorc.'
}

link_file() {
  local source="$1" destination="$2" backup=''
  if [[ -L "$destination" && "$(readlink -f -- "$destination")" == "$source" ]]; then
    ui_notice "Already linked: $destination"
    return
  fi
  if [[ -e "$destination" || -L "$destination" ]]; then
    backup="$destination.bak.$STAMP"
    [[ ! -e "$backup" && ! -L "$backup" ]] || fail "Backup already exists: $backup"
    if [[ -L "$destination" && -f "$destination" ]]; then
      # Freeze old linked contents; later Git updates must not alter the backup.
      as_user_output quiet cp -pL -- "$destination" "$backup"
      as_user_output quiet rm -- "$destination"
    else
      as_user_output quiet mv -- "$destination" "$backup"
    fi
    ui_notice "Backup: $backup"
  fi
  INSTALLED+=("$destination")
  BACKUPS+=("$backup")
  as_user_output quiet ln -s -- "$source" "$destination"
  ui_notice "Linked: $destination"
}

activate_config() {
  local module destination
  local -a sources=("$REPO/.zshrc" "$REPO/.p10k.zsh" "$REPO/.nanorc" "$REPO/bin/zshcfg")
  local -a destinations=("$CONFIG_HOME/.zshrc" "$CONFIG_HOME/.p10k.zsh" "$CONFIG_HOME/.nanorc" "$CONFIG_HOME/.local/bin/zshcfg")
  for module in env options aliases functions keybinds; do
    sources+=("$REPO/zsh/$module.zsh")
    destinations+=("$CONFIG_HOME/.zsh_config/$module.zsh")
  done
  # Keep the module directory real so local.zsh stays outside the checkout.
  [[ ! -L "$CONFIG_HOME/.zsh_config" ]] || fail 'Existing ~/.zsh_config is a symlink; preserve/move it before installing individual module links.'
  as_user_output quiet mkdir -p -- "$CONFIG_HOME/.zsh_config" "$CONFIG_HOME/.local/bin"
  for destination in "${destinations[@]}"; do
    [[ ! -d "$destination" ]] || fail "A directory occupies a file destination: $destination"
  done
  for module in "${sources[@]}"; do [[ -f "$module" ]] || fail "Missing source: $module"; done

  ACTIVATING=true
  local i
  for (( i=0; i<${#sources[@]}; i++ )); do link_file "${sources[i]}" "${destinations[i]}"; done
  # Never overwrite an existing local override (including symlinks).
  if [[ ! -e "$CONFIG_HOME/.zsh_config/local.zsh" && ! -L "$CONFIG_HOME/.zsh_config/local.zsh" ]]; then
    (umask 077; as_user_output quiet cp -- "$REPO/zsh/local.example.zsh" "$CONFIG_HOME/.zsh_config/local.zsh")
  fi
  ACTIVATING=false
}

offer_default_shell() {
  LOGIN_OUTCOME=skipped
  [[ "$NO_CHSH" != true ]] || return 0
  # Alternate homes are for fixtures and staging.
  [[ "$CONFIG_HOME" == "$INSTALL_HOME" ]] || return 0
  local zsh_path
  zsh_path="$(command -v zsh)"
  [[ "$INSTALL_SHELL" != "$zsh_path" ]] || return 0
  ui_handoff
  if confirm 'Set Zsh as the default login shell?' 'y/N'; then
    if ! grep -qxF "$zsh_path" /etc/shells; then
      ui_notice "Zsh must be listed in /etc/shells first: $zsh_path"
      LOGIN_OUTCOME=warning
      return 0
    fi
    if as_user chsh -s "$zsh_path"; then
      ui_notice 'Default login shell set to Zsh.'
      LOGIN_OUTCOME=done
    else
      ui_notice "Login shell unchanged. Run: chsh -s $zsh_path"
      LOGIN_OUTCOME=warning
    fi
  fi
}

ui_header
show_install_prompt || { ui_notice 'Installation cancelled.'; exit 0; }
as_user mkdir -p -- "$CONFIG_HOME/.local/state/zshcfg"
LOG_FILE="$CONFIG_HOME/.local/state/zshcfg/install-$STAMP.log"
as_user bash -c 'umask 077; set -o noclobber; : > "$1"' install-log "$LOG_FILE"
ui_open "$LOG_FILE"

{
  if [[ "$SKIP_DEPS" != true ]]; then
    install_dependencies
  else
    ui_notice 'Dependency installation skipped; using existing tools.'
    for index in 0 1 2 3 4; do ui_skip "$index"; done
  fi
} >> "$LOG_FILE" 2>&1

# A new checkout can prompt through Git. Running as the original sudo caller
# can also prompt, so only animate unprivileged, already-existing checkouts.
checkout_display=static
dotfiles_display=static
if (( EUID != 0 || INSTALL_UID == 0 )); then
  dotfiles_display=animate
  if [[ -e "$REPO" ]]; then checkout_display=animate; fi
fi
ui_begin 5 "$checkout_display"
{
  ui_notice 'Checking Git and Zsh'
  command -v git >/dev/null 2>&1 || fail 'Git is required.'
  command -v zsh >/dev/null 2>&1 || fail 'Zsh is required.'
  prepare_repo
} >> "$LOG_FILE" 2>&1
ui_end done
ui_begin 6 "$dotfiles_display"
activate_config >> "$LOG_FILE" 2>&1
ui_end done
ui_begin 7 static
offer_default_shell
ui_end "$LOGIN_OUTCOME"
ui_summary 0 ${BACKUPS[@]+"${BACKUPS[@]}"}
