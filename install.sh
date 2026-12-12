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
UI_DETAILS=('' '' '' '' '' '' '' '')
UI_TOTAL=${#UI_LABELS[@]} UI_DONE=0 UI_UNCHANGED=0 UI_SKIPPED=0 UI_WARNINGS=0 UI_FAILED=0
UI_INDEX=-1 UI_STARTED=0 UI_STEP_STARTED=0 UI_FRAME_HEIGHT=0
UI_ANIMATE=false UI_VERBOSE=false UI_UTF8=false UI_MIRROR=false
UI_SPINNER_PID='' UI_CURSOR_HIDDEN=false UI_PREVIEW=false
UI_LOG='' UI_STAGE='Preflight' UI_WIDTH=0 UI_STARTED_AT=''
UI_BRAND='' UI_RESET='' UI_BOLD='' UI_CYAN='' UI_GREEN='' UI_YELLOW='' UI_RED='' UI_DIM=''
UI_LIGHT_TEAL='' UI_LIGHT_YELLOW='' UI_GRAY=''

ui_setup() {
  local plain="$1" no_color="$2" preview="$3" columns="${COLUMNS:-}" rows="${LINES:-}"
  local locale_name="${LC_ALL:-${LC_CTYPE:-${LANG:-}}}"
  UI_PREVIEW="$preview"
  UI_STARTED=$SECONDS
  UI_STARTED_AT="$(date '+%Y-%m-%d %H:%M:%S %Z' 2>/dev/null || true)"
  case "$locale_name" in
    *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) UI_UTF8=true ;;
  esac
  if command -v tee >/dev/null 2>&1; then UI_MIRROR=true; fi
  if [[ ! -t 1 || "${TERM:-dumb}" == dumb ]]; then return 0; fi
  if [[ -z "$columns" ]] && command -v tput >/dev/null 2>&1; then
    columns="$(tput cols 2>/dev/null || true)"
  fi
  if [[ "$columns" =~ ^[0-9]{1,4}$ ]] && (( 10#$columns >= 32 )); then
    UI_WIDTH=$((10#$columns))
  fi
  if [[ -n "${NO_COLOR+x}" || "$plain" == true || "$no_color" == true ]]; then return 0; fi
  UI_BRAND=$'\033[95m'
  UI_RESET=$'\033[0m' UI_BOLD=$'\033[1m' UI_CYAN=$'\033[36m' UI_GREEN=$'\033[32m'
  UI_YELLOW=$'\033[33m' UI_RED=$'\033[31m' UI_DIM=$'\033[2m'
  UI_LIGHT_TEAL=$'\033[96m' UI_LIGHT_YELLOW=$'\033[93m' UI_GRAY=$'\033[37m'
  if [[ "$UI_VERBOSE" == true ]] || (( UI_WIDTH == 0 )); then return 0; fi
  if [[ -z "$rows" ]] && command -v tput >/dev/null 2>&1; then
    rows="$(tput lines 2>/dev/null || true)"
  fi
  if [[ "$rows" =~ ^[0-9]{1,4}$ ]] && (( 10#$rows > 0 && 10#$rows <= UI_TOTAL + 1 )); then
    return 0
  fi
  UI_ANIMATE=true
}

ui_os_name() {
  local release=/etc/os-release key value name= pretty=
  [[ -r "$release" ]] || release=/usr/lib/os-release
  if [[ -r "$release" ]]; then
    while IFS='=' read -r key value || [[ -n "$key" ]]; do
      case "$value" in \"*\"|\'*\') value="${value:1:${#value}-2}" ;; esac
      case "$key" in NAME) name="$value" ;; PRETTY_NAME) pretty="$value" ;; esac
    done < "$release"
  fi
  printf '%s' "${pretty:-${name:-$(uname -s 2>/dev/null || printf '%s' "${OSTYPE:-unknown}")}}"
}

ui_uptime() {
  local elapsed days hours minutes
  if [[ ! -r /proc/uptime ]] || ! read -r elapsed _ < /proc/uptime; then return 0; fi
  elapsed="${elapsed%%.*}"
  [[ "$elapsed" =~ ^[0-9]+$ ]] || return 0
  elapsed=$((10#$elapsed))
  days=$((elapsed / 86400)) hours=$((elapsed / 3600 % 24)) minutes=$((elapsed / 60 % 60))
  if (( days > 0 )); then printf '%dd ' "$days"; fi
  if (( elapsed >= 3600 )); then printf '%dh ' "$hours"; fi
  if (( elapsed >= 60 )); then printf '%dm' "$minutes"; else printf '%ds' "$elapsed"; fi
}

ui_system_row() {
  local label="$1" color="$2" value="$3" width="$4" side="$5" chunk
  value="$(ui_clean "${value:-unavailable}")"
  if [[ "$value" == unavailable ]]; then color="$UI_DIM"; fi
  if (( width == 0 )); then
    printf '  %-8s  %s%s%s\n' "$label" "$color" "$value" "$UI_RESET" >&3
    return
  fi
  while :; do
    chunk="${value:0:width}"
    if (( ${#value} > width )) && [[ "${value:width:1}" != ' ' && "$chunk" == *' '* ]]; then
      chunk="${chunk% *}"
    fi
    printf '  %s%s%s %-8s  %s%s%s%*s %s%s%s\n' "$UI_DIM" "$side" "$UI_RESET" "$label" \
      "$color" "$chunk" "$UI_RESET" "$((width - ${#chunk}))" '' "$UI_DIM" "$side" "$UI_RESET" >&3
    value="${value:${#chunk}}"
    value="${value# }"
    [[ -n "$value" ]] || break
    label=''
  done
}

ui_system_information() {
  local width=0 side='|' rule='-' top_left='+' top_right='+' bottom_left='+' bottom_right='+'
  local title='System Information' heading line
  if (( UI_WIDTH >= 32 )); then
    # Reserve room for the indent, borders, label and a right margin.
    width=$((UI_WIDTH - 17))
    if (( width > 58 )); then width=58; fi
    if [[ "$UI_UTF8" == true ]]; then
      side='│' rule='─' top_left='╭' top_right='╮' bottom_left='╰' bottom_right='╯'
    fi
    heading="$rule $title "
    printf -v line '%*s' "$((width + 12))" ''
    line="${line// /$rule}"
    printf '  %s%s%s %s%s%s %s%s%s\n' "$UI_DIM" "$top_left" "$rule" "$UI_RESET" "$title" \
      "$UI_DIM" "${line:${#heading}}" "$top_right" "$UI_RESET" >&3
  else
    printf '  %s%s%s\n' "$UI_BOLD" "$title" "$UI_RESET" >&3
  fi
  ui_system_row OS "$UI_LIGHT_TEAL" "$1" "$width" "$side"
  ui_system_row Kernel "$UI_LIGHT_TEAL" "$2" "$width" "$side"
  ui_system_row Uptime "$UI_LIGHT_YELLOW" "$3" "$width" "$side"
  ui_system_row CPU "$UI_LIGHT_TEAL" "$4" "$width" "$side"
  ui_system_row RAM "$UI_LIGHT_YELLOW" "$5" "$width" "$side"
  ui_system_row 'Local IP' "$UI_LIGHT_TEAL" "$6" "$width" "$side"
  if (( width > 0 )); then
    printf '  %s%s%s%s%s\n' "$UI_DIM" "$bottom_left" "$line" "$bottom_right" "$UI_RESET" >&3
  fi
}

ui_header() {
  local system kernel uptime cpu='' cores ram='' ip_address=''
  system="$(ui_os_name)"
  kernel="$(uname -r 2>/dev/null || true)"
  uptime="$(ui_uptime)"
  if [[ -r /proc/cpuinfo ]]; then
    cpu="$(LC_ALL=C awk -F ': *' '$1 ~ /^model name[[:space:]]*$/ { print $2; exit }' /proc/cpuinfo 2>/dev/null || true)"
  fi
  if [[ -z "$cpu" ]]; then cpu="$(uname -m 2>/dev/null || true)"; fi
  cores="$(getconf _NPROCESSORS_ONLN 2>/dev/null || true)"
  if [[ -n "$cpu" && "$cores" =~ ^[1-9][0-9]*$ ]]; then
    if [[ "$cores" == 1 ]]; then cpu+=' (1 logical CPU)'; else cpu+=" ($cores logical CPUs)"; fi
  fi
  if [[ -r /proc/meminfo ]]; then
    ram="$(LC_ALL=C awk '
      $1 == "MemTotal:" { total = $2 }
      $1 == "MemAvailable:" { available = $2 }
      END {
        if (available != "" && total > 0) printf "%.1f / %.1f GiB available", available / 1048576, total / 1048576
        else if (total > 0) printf "%.1f GiB total", total / 1048576
      }' /proc/meminfo 2>/dev/null || true)"
  fi
  if command -v ip >/dev/null 2>&1; then
    ip_address="$(ip -o address show scope global 2>/dev/null | LC_ALL=C awk '
      $3 == "inet" && !ipv4 { split($4, address, "/"); ipv4 = address[1] }
      $3 == "inet6" && !ipv6 { split($4, address, "/"); ipv6 = address[1] }
      END { if (ipv4 || ipv6) print (ipv4 ? ipv4 : ipv6) }' || true)"
  fi
  printf '%spvtcfg%s init\n%sStarted  %s%s\n\n' "$UI_BOLD$UI_BRAND" "$UI_RESET" \
    "$UI_DIM" "$(ui_clean "${UI_STARTED_AT:-unavailable}")" "$UI_RESET" >&3
  ui_system_information "$system" "$kernel" "$uptime" "$cpu" "$ram" "$ip_address"
  printf '\n' >&3
}

ui_target() {
  printf '%s%s%s | %s | %s%s%s\n' "$UI_BOLD" "$1" "$UI_RESET" "$2" \
    "$UI_CYAN" "$3" "$UI_RESET" >&3
}

ui_notice() { printf '  %s\n' "$*"; }
ui_error() { printf 'zshcfg: %s\n' "$*" >&2; }
ui_help() {
  printf 'Usage: bash install.sh [--safe] [--yes] [--skip-deps] [--no-chsh] [--no-color] [--plain] [--preview] [--verbose]\n'
  printf '%s\n' \
    '  --safe      Review each planned change. Enter or EOF declines.' \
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
    "$UI_DIM" "${2:-${UI_LOG:-(preview)}}" "$UI_RESET" >&3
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
  UI_COLOR="$UI_RESET" UI_REMARK_COLOR=''
  if [[ "$UI_UTF8" == true ]]; then
    case "$state" in
      pending) UI_SYMBOL='·' ;; done) UI_SYMBOL='✔' ;; skipped) UI_SYMBOL='↷' ;;
      warning) UI_SYMBOL='!' ;; failed) UI_SYMBOL='✖' ;; running) UI_SYMBOL="$frame" ;; unchanged) UI_SYMBOL='=' ;;
    esac
  else
    case "$state" in
      pending) UI_SYMBOL='.' ;; done) UI_SYMBOL='+' ;; skipped) UI_SYMBOL='>' ;;
      warning) UI_SYMBOL='!' ;; failed) UI_SYMBOL='x' ;; running) UI_SYMBOL="$frame" ;; unchanged) UI_SYMBOL='=' ;;
    esac
  fi
  case "$state" in
    processing) UI_SYMBOL="$frame"; UI_COLOR="$UI_YELLOW" ;;
    pending|skipped) UI_COLOR="$UI_DIM" ;;
    running) UI_COLOR="$UI_CYAN" ;;
    done|unchanged) UI_COLOR="$UI_GREEN"; UI_REMARK_COLOR="$UI_GREEN" ;;
    warning) UI_COLOR="$UI_BOLD$UI_YELLOW" ;;
    failed) UI_COLOR="$UI_BOLD$UI_RED" ;;
  esac
}

ui_line() {
  local index="$1" state="${UI_STATES[$1]}" frame="$2" elapsed="$3"
  local time='' label="${UI_LABELS[$1]}" width label_color="$UI_GRAY" body
  ui_mark "$state" "$frame"
  if [[ "$state" != pending ]]; then time="${elapsed}s"; fi
  case "$state" in
    running|processing) label_color="$UI_BOLD" ;;
    pending|skipped) label_color="$UI_DIM" ;;
    warning|failed) label_color="$UI_COLOR" ;;
  esac
  local detail="${UI_DETAILS[$index]}" state_label="$state"
  [[ "$state" != running ]] || state_label=checking
  width=$((UI_WIDTH - 6 - ${#time}))
  if (( UI_WIDTH >= 64 )); then
    local detail_width=$((width - 38))
    printf -v body '%s%-11s%s %s%-25s%s %s%-*.*s%s' \
      "$UI_COLOR" "$state_label" "$UI_RESET" "$label_color" "$label" "$UI_RESET" \
      "$UI_REMARK_COLOR" "$detail_width" "$detail_width" "$detail" "$UI_RESET"
  else
    local label_width=${#label}
    if (( label_width > width )); then label_width=$width; fi
    local detail_width=$((width - label_width))
    if [[ -n "$detail" ]]; then detail="  $detail"; fi
    printf -v body '%s%.*s%s%s%-*.*s%s' "$label_color" "$label_width" "$label" "$UI_RESET" \
      "$UI_REMARK_COLOR" "$detail_width" "$detail_width" "$detail" "$UI_RESET"
  fi
  printf -v UI_ROW '\r  %s%s%s %s %s%s%s\033[K\n' "$UI_COLOR" "$UI_SYMBOL" "$UI_RESET" \
    "$body" "$UI_DIM" "$time" "$UI_RESET"
}

ui_clear() {
  if (( UI_FRAME_HEIGHT > 0 )); then
    printf '\033[%dA\r\033[J' "$UI_FRAME_HEIGHT" >&3
    UI_FRAME_HEIGHT=0
  fi
}

ui_draw() {
  local frame="$1" i elapsed screen='' move='' UI_ROW=''
  local resolved=$((UI_DONE + UI_UNCHANGED + UI_SKIPPED + UI_WARNINGS))
  local width=$((UI_WIDTH - 23)) completed filled='' track='' progress_color="$UI_CYAN"
  completed=$((width * resolved / UI_TOTAL))
  if (( UI_FRAME_HEIGHT > 0 )); then printf -v move '\033[%dA' "$UI_FRAME_HEIGHT"; fi
  for ((i = 0; i < UI_TOTAL; i++)); do
    elapsed="${UI_TIMES[$i]}"
    if (( i == UI_INDEX )) && [[ "${UI_STATES[$i]}" == running || "${UI_STATES[$i]}" == processing ]]; then
      elapsed=$((SECONDS - UI_STEP_STARTED))
    fi
    ui_line "$i" "$frame" "$elapsed"
    screen+="$UI_ROW"
  done
  local full='=' empty='-'
  if [[ "$UI_UTF8" == true ]]; then full='━'; empty='─'; fi
  printf -v filled '%*s' "$completed" ''
  printf -v track '%*s' "$((width - completed))" ''
  filled="${filled// /$full}" track="${track// /$empty}"
  if (( UI_FAILED )); then progress_color="$UI_RED"
  elif (( UI_WARNINGS )); then progress_color="$UI_YELLOW"
  elif (( resolved == UI_TOTAL )); then progress_color="$UI_GREEN"; fi
  printf -v UI_ROW '\r  %s[%s%s%s%s%s]%s  %s%d/%d %3d%% stages%s\033[K\n' \
    "$UI_DIM" "$UI_RESET" "$progress_color" "$filled" "$UI_DIM" "$track" "$UI_RESET" \
    "$UI_BOLD$progress_color" "$resolved" "$UI_TOTAL" "$((100 * resolved / UI_TOTAL))" "$UI_RESET"
  printf '%s%s%s\033[J' "$move" "$screen" "$UI_ROW" >&3
  UI_FRAME_HEIGHT=$((UI_TOTAL + 1))
}

ui_spin() {
  local frames='|/-\' frame=1 stopping=false
  trap 'stopping=true' TERM
  while [[ "$stopping" == false ]] && sleep 0.15; do
    if [[ "$stopping" == true ]]; then break; fi
    ui_draw "${frames:frame:1}"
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
    printf '\033[?25l' >&3
    UI_CURSOR_HIDDEN=true
    ui_draw '|'
    ui_spin </dev/null &
    UI_SPINNER_PID=$!
  elif [[ "$UI_ANIMATE" == true ]]; then
    ui_draw '-'
  else
    printf '  %srunning%s  %s%s%s\n' "$UI_CYAN" "$UI_RESET" "$UI_BOLD" "$UI_STAGE" "$UI_RESET" >&3
  fi
}

# Refresh the renderer's snapshot when a measured operation changes.
ui_detail() {
  ui_stop
  UI_DETAILS[$UI_INDEX]="$1"
  if [[ "${2:-}" == work ]]; then UI_STATES[$UI_INDEX]=processing; fi
  if [[ "$UI_ANIMATE" == true ]]; then
    printf '\033[?25l' >&3
    UI_CURSOR_HIDDEN=true
    ui_draw '|'
    ui_spin </dev/null &
    UI_SPINNER_PID=$!
  else
    printf '           %s\n' "$1" >&3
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
  if [[ -n "${2:-}" ]]; then UI_DETAILS[$UI_INDEX]="$2"; fi
  UI_STATES[$UI_INDEX]="$state" UI_TIMES[$UI_INDEX]="$elapsed"
  case "$state" in
    done) UI_DONE=$((UI_DONE + 1)) ;;
    unchanged) UI_UNCHANGED=$((UI_UNCHANGED + 1)) ;;
    skipped) UI_SKIPPED=$((UI_SKIPPED + 1)) ;;
    warning) UI_WARNINGS=$((UI_WARNINGS + 1)) ;;
    failed) UI_FAILED=$((UI_FAILED + 1)) ;;
  esac
  if [[ "$UI_ANIMATE" == true ]]; then
    ui_draw '-'
  else
    ui_mark "$state"
    printf '  %s%-8s%s %s%s%s (%ss) %s%s%s\n' "$UI_COLOR" "$state" "$UI_RESET" \
      "$UI_GRAY" "$UI_STAGE" "$UI_RESET" "$elapsed" "$UI_REMARK_COLOR" "${UI_DETAILS[$UI_INDEX]}" "$UI_RESET" >&3
  fi
  if [[ -n "$UI_LOG" && "$state" != failed ]]; then
    printf '\n%s: %s (%ss)\n' "$UI_STAGE" "$state" "$elapsed" >> "$UI_LOG" || true
  fi
  UI_INDEX=-1
}

ui_skip() {
  UI_INDEX="$1" UI_STAGE="${UI_LABELS[$1]}" UI_STEP_STARTED=$SECONDS
  ui_end skipped "${2:-}"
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
  local status="$1" style='' reset=''
  if (( UI_FAILED == 0 )); then UI_FAILED=1; fi
  if [[ -t 5 ]]; then style="$UI_BOLD$UI_RED"; reset="$UI_RESET"; fi
  printf '%szshcfg: Failed during %s (exit %s)%s\n' "$style" "$UI_STAGE" "$status" "$reset" >&5
  if [[ -n "$UI_LOG" ]]; then
    if [[ -s "$UI_LOG" ]]; then tail -n 5 -- "$UI_LOG" >&5 || true; fi
    printf 'log: %s\n' "$UI_LOG" >&5
  else
    printf 'log: unavailable\n' >&5
  fi
  printf 'Resolve the reported error and rerun the installer.\n' >&5
}

ui_summary() {
  local status="$1" path label='backups:' warning_color="$UI_DIM" failure_color="$UI_DIM"
  shift
  if (( UI_WARNINGS > 0 )); then warning_color="$UI_BOLD$UI_YELLOW"; fi
  if (( UI_FAILED > 0 )); then failure_color="$UI_BOLD$UI_RED"; fi
  local result='Installation complete' result_color="$UI_GREEN"
  if (( status != 0 )); then
    result='Installation stopped' result_color="$UI_RED"
  elif [[ "${PARTIAL:-false}" == true ]]; then
    result='Installation partially complete' result_color="$UI_YELLOW"
  elif (( UI_WARNINGS > 0 )); then
    result='Installation complete with warnings' result_color="$UI_YELLOW"
  fi
  printf '\n%s%s%s\n' "$UI_BOLD$result_color" "$result" "$UI_RESET" >&3
  printf '%sdone %d%s | %sunchanged %d%s | %sskipped %d%s | %swarnings %d%s | %sfailed %d%s | %stotal %ss%s\n' \
    "$UI_GREEN" "$UI_DONE" "$UI_RESET" "$UI_GREEN" "$UI_UNCHANGED" "$UI_RESET" "$UI_DIM" "$UI_SKIPPED" "$UI_RESET" \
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
  if [[ "$status" == 0 && "$UI_PREVIEW" == false && "${CONFIG_READY:-false}" == true ]]; then
    printf 'next: %s%s%s\n' "$UI_BOLD$UI_CYAN" 'exec zsh' "$UI_RESET" >&3
  fi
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
      5) mode=animate; UI_DETAILS[i]='Validating syntax' ;;
      6) mode=animate; UI_DETAILS[i]='Linking .zshrc' ;;
    esac
    ui_begin "$i" "$mode"
    if [[ "$UI_ANIMATE" == true && "$mode" == animate ]]; then sleep 0.65; fi
    case "$i" in
      0) ui_end unchanged 'All 10 already available' ;;
      2|3|4) ui_end done 'Component verified' ;;
      7) ui_end warning ;;
      *) ui_end done ;;
    esac
  done
  ui_summary 0
}
# END GENERATED UI

fail() { ui_error "$*"; exit 1; }

declare -a INSTALLED=() BACKUPS=() LINK_SOURCES=()
ACTIVATING=false
AUTH_PID=''
ADMIN_LOG_DIR='' TARGET_LOG=''
PARTIAL=false CONFIG_READY=false COMPONENTS_READY=true TOOLS_READY=true
exec 3>&1 4<&0 5>&2

# Config activation is reversible. Dependencies and the checkout are kept on failure.
rollback() {
  local result=$? i
  if [[ -n "$AUTH_PID" ]]; then kill "$AUTH_PID" 2>/dev/null || true; wait "$AUTH_PID" 2>/dev/null || true; fi
  ui_stop || true
  if (( result != 0 && UI_INDEX >= 0 )); then ui_end failed || true; fi
  if [[ "$ACTIVATING" == true ]]; then
    ui_error 'Activation failed; restoring replaced configuration files.' 2>&5
    set +e
    for (( i=${#INSTALLED[@]}-1; i>=0; i-- )); do
      if [[ -z "${BACKUPS[i]}" ]]; then
        if [[ -z "${LINK_SOURCES[i]}" || ( -L "${INSTALLED[i]}" && "${INSTALLED[i]}" -ef "${LINK_SOURCES[i]}" ) ]]; then
          as_user rm -f -- "${INSTALLED[i]}"
        fi
      elif [[ -e "${BACKUPS[i]}" || -L "${BACKUPS[i]}" ]]; then
        # A failed copy or move can leave the original in place.
        if [[ -e "${INSTALLED[i]}" || -L "${INSTALLED[i]}" ]]; then
          [[ -L "${INSTALLED[i]}" && "${INSTALLED[i]}" -ef "${LINK_SOURCES[i]}" ]] || continue
        fi
        as_user mv -T -- "${BACKUPS[i]}" "${INSTALLED[i]}"
      fi
    done
  fi
  if (( result != 0 )); then
    publish_admin_log || true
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
if (( EUID == 0 )) && [[ -n "${SUDO_USER:-}" ]]; then
  caller_record="$(getent passwd "$SUDO_USER")" || fail "Cannot resolve sudo caller: $SUDO_USER"
  IFS=: read -r INSTALL_USER _ INSTALL_UID _ _ INSTALL_HOME _ <<< "$caller_record"
  [[ "$INSTALL_UID" =~ ^[0-9]+$ && "$INSTALL_UID" == "${SUDO_UID:-}" ]] || fail 'Sudo caller name and UID do not match.'
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
CONFIG_HOME="${ZSHCFG_HOME:-$INSTALL_HOME}"
[[ "$CONFIG_HOME" == /* && "$CONFIG_HOME" != / ]] || { printf 'An absolute, non-root home path is required.\n' >&2; exit 1; }
REPO="$CONFIG_HOME/.local/share/zshcfg/repo"
REMOTE="${ZSHCFG_REMOTE:-https://github.com/UnExplainableFish52/pvtcfg.git}"
BRANCH="${ZSHCFG_BRANCH:-main}"
SAFE=false
SKIP_DEPS=false
NO_CHSH=false
STAMP="$(date +%Y-%m-%d_%H-%M-%S)-$$"
LOG_FILE=''
PLAIN=false PREVIEW=false NO_ANSI=false

approve() {
  [[ "$SAFE" == true ]] || return 0
  ui_handoff
  local answer
  while true; do
    printf '%s [y/N] ' "$1" >&3
    if ! IFS= read -r answer <&4; then answer=n; fi
    case "${answer%$'\r'}" in
      [yY]|[yY][eE][sS]) return 0 ;;
      ''|[nN]|[nN][oO]) PARTIAL=true; return 1 ;;
      *) printf 'Enter y or n.\n' >&3 ;;
    esac
  done
}

authorize() {
  (( EUID != 0 )) || return 0
  command -v sudo >/dev/null || fail 'Install sudo or use an authorized administrator account.'
  printf '%sAuthentication%s\n' "$UI_BOLD$UI_CYAN" "$UI_RESET" >&3
  sudo -v <&4 >&3 2>&5 || fail 'Sudo authorization failed before installation.'
  printf '\n' >&3
  (
    sleeper=''
    trap '[[ -z "$sleeper" ]] || kill "$sleeper" 2>/dev/null; exit 0' TERM
    while kill -0 "$$" 2>/dev/null; do
      sleep 45 & sleeper=$!
      wait "$sleeper" || exit
      kill -0 "$$" 2>/dev/null || exit
      sudo -n -v || exit
    done
  ) </dev/null >/dev/null 2>&1 3>&- 4<&- 5>&- &
  AUTH_PID=$!
}

as_admin() {
  if (( EUID == 0 )); then ui_external quiet "$@"
  else ui_external quiet sudo -n "$@"; fi
}

as_user() {
  if (( EUID == 0 && INSTALL_UID != 0 )); then
    sudo -n -H -u "$INSTALL_USER" -- env GIT_TERMINAL_PROMPT=0 "$@"
  else
    "$@"
  fi
}

show_font_hint() {
  [[ "$CONFIG_READY" == true && "$CONFIG_HOME" == "$INSTALL_HOME" ]] || return 0
  [[ -z "${SSH_CONNECTION:-}${SSH_CLIENT:-}${WSL_DISTRO_NAME:-}${WSL_INTEROP:-}" ]] || return 0
  command -v fc-list >/dev/null 2>&1 || return 0
  local kernel families
  kernel="$(uname -r 2>/dev/null || true)"
  [[ "${kernel,,}" != *microsoft* ]] || return 0
  families="$(as_user fc-list -f '%{family}\n' 2>/dev/null)" || return 0
  if ! LC_ALL=C grep -Eiq '(^|,)[[:space:]]*Hack (Nerd Font|NF)( (Mono|Propo))?([[:space:]]*,|$)' <<< "$families"; then
    printf '      %sIf icons look wrong, install and select Hack Nerd Font Mono.%s\n' \
      "$UI_LIGHT_YELLOW" "$UI_RESET" >&3
  fi
}

publish_admin_log() {
  [[ -n "$ADMIN_LOG_DIR" ]] || return 0
  # Open the destination as the original user and refuse to replace a file.
  if as_user bash -c 'umask 077; set -o noclobber; cat > "$1"' install-log "$TARGET_LOG" < "$LOG_FILE"; then
    rm -f -- "$LOG_FILE"
    rmdir -- "$ADMIN_LOG_DIR"
    ADMIN_LOG_DIR=''
    LOG_FILE="$TARGET_LOG" UI_LOG="$TARGET_LOG"
  else
    UI_LOG="$LOG_FILE"
    ui_error "Could not copy the log. The private log is at $LOG_FILE." >&5
    return 1
  fi
}

for option in "$@"; do
  case "$option" in
    --yes) : ;;  # Compatibility: automatic is the default.
    --safe) SAFE=true ;;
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

tool_available() {
  case "$1" in
    bat) command -v bat >/dev/null || command -v batcat >/dev/null ;;
    venv) python3 -c 'import venv, ensurepip' >/dev/null 2>&1 ;;
    *) command -v "$1" >/dev/null ;;
  esac
}

install_packages() {
  local tool manager package candidate needs_index=false
  local -a tools=(zsh git curl nano python3 venv fzf rg bat eza)
  local -a missing=() packages=() unavailable=()
  for tool in "${tools[@]}"; do
    if tool_available "$tool"; then continue; fi
    missing+=("$tool")
    case "$tool" in fzf|rg|bat|eza) ;; *) needs_index=true ;; esac
  done
  if (( ${#missing[@]} == 0 )); then ui_end unchanged "All ${#tools[@]} already available"; return; fi
  ui_detail "$((${#tools[@]} - ${#missing[@]})) available, ${#missing[@]} missing: ${missing[*]}"
  if ! approve "Install missing tools (${missing[*]})?"; then
    if ! tool_available zsh || ! tool_available git; then TOOLS_READY=false; fi
    ui_end skipped Declined
    return
  fi
  for manager in apt-get dnf pacman zypper apk; do command -v "$manager" >/dev/null && break; done
  command -v "$manager" >/dev/null || fail "Install missing tools manually: ${missing[*]}"
  ui_detail "Checking $manager repositories" work
  if [[ "$manager" == apt-get ]]; then
    if [[ "$needs_index" == true ]] || ! compgen -G '/var/lib/apt/lists/*Packages*' >/dev/null; then as_admin apt-get update; fi
  fi
  for tool in "${missing[@]}"; do
    package="$tool"
    case "$tool" in
      rg) package=ripgrep ;;
      python3) [[ "$manager" != pacman ]] || package=python ;;
      venv) case "$manager" in apt-get) package=python3-venv ;; pacman) package=python ;; *) package=python3 ;; esac ;;
    esac
    case "$tool" in
      fzf|rg|bat|eza)
        if [[ "$manager" == apt-get ]]; then
          candidate="$(LC_ALL=C apt-cache policy "$package" | awk '/Candidate:/ {print $2}')"
          if [[ -z "$candidate" || "$candidate" == '(none)' ]]; then unavailable+=("$tool"); continue; fi
        fi ;;
    esac
    [[ " ${packages[*]} " == *" $package "* ]] || packages+=("$package")
  done
  if (( ${#packages[@]} )); then
    ui_detail "Installing ${packages[*]}" work
    case "$manager" in
      apt-get) as_admin env DEBIAN_FRONTEND=noninteractive apt-get install -y "${packages[@]}" ;;
      dnf) as_admin dnf install -y "${packages[@]}" ;;
      pacman) as_admin pacman -S --needed --noconfirm "${packages[@]}" ;;
      zypper) as_admin zypper --non-interactive install "${packages[@]}" ;;
      apk) as_admin apk add "${packages[@]}" ;;
    esac
  fi
  for tool in "${tools[@]}"; do
    [[ " ${unavailable[*]} " == *" $tool "* ]] || tool_available "$tool" || fail "Unavailable after installation: $tool"
  done
  if (( ${#unavailable[@]} )); then
    ui_end warning "$((${#tools[@]} - ${#unavailable[@]})) available; optional unavailable: ${unavailable[*]}"
  else ui_end done "All ${#tools[@]} available"; fi
}

clone_dependency() {
  local index="$1" url="$2" destination="$3" expected="$4" outcome=unchanged
  ui_begin "$index" animate
  ui_notice "Shell component: ${destination##*/}"
  if [[ ! -e "$destination" ]]; then
    if [[ "$index" != 1 && ! -f "$CONFIG_HOME/.oh-my-zsh/oh-my-zsh.sh" ]]; then
      COMPONENTS_READY=false
      ui_end skipped 'Needs Oh My Zsh'
      return
    fi
    if ! approve "Install ${UI_LABELS[$index]}?"; then COMPONENTS_READY=false; ui_end skipped Declined; return; fi
    ui_detail "Installing ${UI_LABELS[$index]}" work
    ui_external quiet as_user mkdir -p -- "$(dirname -- "$destination")"
    ui_external quiet as_user git clone --depth=1 "$url" "$destination"
    outcome=done
  fi
  [[ -f "$destination/$expected" ]] || fail "Incomplete dependency: $destination (expected $expected)."
  ui_end "$outcome" 'Component verified'
}

install_dependencies() {
  ui_begin 0 animate
  install_packages
  if [[ "$TOOLS_READY" == false ]]; then
    for index in 1 2 3 4; do ui_skip "$index" 'Needs Zsh and Git'; done
    return
  fi
  # Clone directly: the Oh My Zsh installer must not overwrite .zshrc first.
  clone_dependency 1 https://github.com/ohmyzsh/ohmyzsh.git "$CONFIG_HOME/.oh-my-zsh" oh-my-zsh.sh
  clone_dependency 2 https://github.com/romkatv/powerlevel10k.git "$CONFIG_HOME/.oh-my-zsh/custom/themes/powerlevel10k" powerlevel10k.zsh-theme
  clone_dependency 3 https://github.com/zsh-users/zsh-autosuggestions.git "$CONFIG_HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions" zsh-autosuggestions.plugin.zsh
  clone_dependency 4 https://github.com/zsh-users/zsh-syntax-highlighting.git "$CONFIG_HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting" zsh-syntax-highlighting.plugin.zsh
}

validate_zsh() {
  if as_user env LC_ALL=C grep -q $'\r$' -- "$1"; then fail "CRLF in $1. Save with LF line endings and rerun."; fi
  ui_external quiet as_user zsh -n -f "$1"
}

prepare_repo() {
  if [[ ! -e "$REPO" ]]; then
    if ! approve 'Clone the configuration checkout?'; then CHECKOUT_STATE=skipped; CHECKOUT_DETAIL=Declined; return; fi
    ui_detail 'Cloning configuration' work
    ui_external quiet as_user mkdir -p -- "$(dirname -- "$REPO")"
  fi
  [[ ! -L "$REPO" ]] || fail "The permanent checkout cannot be a symlink: $REPO"
  if [[ -e "$REPO" ]]; then
    [[ -d "$REPO/.git" ]] || fail "Existing path is not a normal Git checkout: $REPO"
    CHECKOUT_STATE=unchanged
    local changes
    changes="$(as_user git -C "$REPO" status --porcelain --untracked-files=no)"
    if [[ -n "$changes" ]]; then CHECKOUT_DETAIL='Local edits preserved'; else CHECKOUT_DETAIL='Existing checkout'; fi
  elif [[ -f "$SCRIPT_DIR/.zshrc" && -f "$SCRIPT_DIR/bin/zshcfg" && -d "$SCRIPT_DIR/.git" ]]; then
    local source_status
    source_status="$(as_user git -C "$SCRIPT_DIR" status --porcelain)" || fail 'The installing user must be able to read the source Git checkout.'
    [[ -z "$source_status" ]] || fail 'The source checkout has uncommitted changes. Commit them before installing.'
    ui_external quiet as_user git clone --no-hardlinks "$SCRIPT_DIR" "$REPO"
    # A local clone should continue syncing with the original online remote.
    local source_remote source_branch
    source_remote="$(as_user git -C "$SCRIPT_DIR" remote get-url origin 2>/dev/null || printf '%s' "$REMOTE")"
    ui_external quiet as_user git -C "$REPO" remote set-url origin "$source_remote"
    source_branch="$(as_user git -C "$REPO" symbolic-ref --short HEAD)"
    ui_external quiet as_user git -C "$REPO" config "branch.$source_branch.remote" origin
    ui_external quiet as_user git -C "$REPO" config "branch.$source_branch.merge" "refs/heads/$source_branch"
  else
    ui_external quiet as_user git clone --branch "$BRANCH" "$REMOTE" "$REPO"
  fi
  [[ -f "$REPO/bin/zshcfg" && -f "$REPO/.zshrc" && -f "$REPO/VERSION" && -d "$REPO/zsh" ]] || fail 'The selected remote does not contain the new zshcfg layout. Select the implementation branch until it is merged.'
  ui_notice 'Validating shell syntax'
  ui_external quiet as_user bash -n "$REPO/install.sh"
  ui_external quiet as_user bash -n "$REPO/bin/zshcfg"
  local file
  for file in "$REPO/.zshrc" "$REPO/.p10k.zsh" "$REPO"/zsh/*.zsh; do validate_zsh "$file"; done
  [[ -f "$REPO/.nanorc" ]] || fail 'The checkout is missing .nanorc.'
}

link_file() {
  local source="$1" destination="$2" backup=''
  if [[ -L "$destination" && "$destination" -ef "$source" ]]; then
    ui_notice "Already linked: $destination"
    return
  fi
  if [[ -e "$destination" || -L "$destination" ]]; then
    backup="$destination.bak.$STAMP"
    [[ ! -e "$backup" && ! -L "$backup" ]] || fail "Backup already exists: $backup"
  fi
  INSTALLED+=("$destination") BACKUPS+=("$backup") LINK_SOURCES+=("$source")
  if [[ -n "$backup" ]]; then
    if [[ -L "$destination" && -f "$destination" ]]; then
      # Freeze old linked contents; later Git updates must not alter the backup.
      ui_external quiet as_user cp -pL -- "$destination" "$backup"
      ui_external quiet as_user rm -- "$destination"
    else
      ui_external quiet as_user mv -T -- "$destination" "$backup"
    fi
    ui_notice "Backup: $backup"
  fi
  ui_external quiet as_user ln -sT -- "$source" "$destination"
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
  for destination in "${destinations[@]}"; do
    [[ ! -d "$destination" ]] || fail "A directory occupies a file destination: $destination"
  done
  for module in "${sources[@]}"; do [[ -f "$module" ]] || fail "Missing source: $module"; done

  local i changes=0 backups=0 local_file="$CONFIG_HOME/.zsh_config/local.zsh"
  for ((i=0; i<${#sources[@]}; i++)); do
    destination="${destinations[i]}"
    if [[ -L "$destination" && "$destination" -ef "${sources[i]}" ]]; then continue; fi
    changes=$((changes + 1))
    if [[ -e "$destination" || -L "$destination" ]]; then backups=$((backups + 1)); fi
  done
  if [[ -e "$local_file" || -L "$local_file" ]]; then
    [[ -f "$local_file" && -r "$local_file" ]] || fail "Repair the unreadable local override: $local_file"
    validate_zsh "$local_file"
  fi
  if (( changes == 0 )) && [[ -f "$local_file" || -L "$local_file" ]]; then
    CONFIG_READY=true; DEPLOY_STATE=unchanged; DEPLOY_DETAIL='Managed links verified'; return
  fi
  DEPLOY_DETAIL="Links: $changes, backups: $backups"
  if ! approve "Apply configuration ($DEPLOY_DETAIL)?"; then DEPLOY_STATE=skipped; DEPLOY_DETAIL=Declined; return; fi
  ui_detail "$DEPLOY_DETAIL" work
  ui_external quiet as_user mkdir -p -- "$CONFIG_HOME/.zsh_config" "$CONFIG_HOME/.local/bin"
  ACTIVATING=true
  for (( i=0; i<${#sources[@]}; i++ )); do link_file "${sources[i]}" "${destinations[i]}"; done
  # Never overwrite an existing local override (including symlinks).
  if [[ ! -e "$CONFIG_HOME/.zsh_config/local.zsh" && ! -L "$CONFIG_HOME/.zsh_config/local.zsh" ]]; then
    INSTALLED+=("$local_file") BACKUPS+=('') LINK_SOURCES+=('')
    ui_external quiet as_user install -m 600 -- "$REPO/zsh/local.example.zsh" "$local_file"
  fi
  for ((i=0; i<${#sources[@]}; i++)); do
    [[ -L "${destinations[i]}" && "${destinations[i]}" -ef "${sources[i]}" ]] || fail "Link verification failed: ${destinations[i]}"
  done
  CONFIG_READY=true
  ACTIVATING=false
}

account_shell() {
  local record
  record="$(getent passwd "$INSTALL_USER")" && printf '%s\n' "${record##*:}"
}

offer_default_shell() {
  LOGIN_OUTCOME=skipped
  [[ "$NO_CHSH" != true ]] || return 0
  # Alternate homes are for fixtures and staging.
  [[ "$CONFIG_HOME" == "$INSTALL_HOME" ]] || return 0
  local current_shell zsh_path registered_shell
  zsh_path="$(command -v zsh)"
  if ! current_shell="$(account_shell)"; then
    LOGIN_DETAIL="Could not look up the login shell for $INSTALL_USER."
    LOGIN_OUTCOME=warning
    return 0
  fi
  if [[ "$current_shell" == */zsh && "$current_shell" -ef "$zsh_path" ]]; then
    LOGIN_DETAIL="Zsh is already your default login shell ($current_shell)."
    LOGIN_OUTCOME=unchanged
    return 0
  fi
  if ! approve "Set Zsh as the login shell for $INSTALL_USER?"; then
    LOGIN_DETAIL="Keeping your current login shell ($current_shell)."
    return 0
  fi

  # Distributions can register /bin/zsh while PATH finds /usr/bin/zsh.
  if ! grep -qxF -- "$zsh_path" /etc/shells 2>/dev/null && [[ -r /etc/shells ]]; then
    while read -r registered_shell _; do
      if [[ "$registered_shell" == /*/zsh && "$registered_shell" -ef "$zsh_path" ]]; then
        zsh_path="$registered_shell"
        break
      fi
    done < /etc/shells
  fi
  LOGIN_OUTCOME=warning
  if ! grep -qxF -- "$zsh_path" /etc/shells 2>/dev/null; then
    LOGIN_DETAIL="Could not change the login shell. Ask your administrator to register $zsh_path in /etc/shells, then rerun."
    return 0
  fi
  ui_detail "Setting $zsh_path for $INSTALL_USER" work
  if command -v chsh >/dev/null; then
    as_admin chsh -s "$zsh_path" "$INSTALL_USER"
  else
    as_admin usermod -s "$zsh_path" "$INSTALL_USER"
  fi
  if current_shell="$(account_shell)" && [[ "$current_shell" == "$zsh_path" ]]; then
    LOGIN_DETAIL="Default login shell set to Zsh ($current_shell)."
    LOGIN_OUTCOME=done
  else
    LOGIN_DETAIL="Could not verify the login-shell change. After resolving the error, rerun the installer."
  fi
}

if [[ "$CONFIG_HOME" == "$INSTALL_HOME" && "$(uname -s)" == Linux ]]; then
  account="$(getent passwd "$INSTALL_USER")" || fail "Cannot resolve the target account: $INSTALL_USER"
  IFS=: read -r _ _ account_uid _ _ account_home _ <<< "$account"
  [[ "$account_uid" == "$INSTALL_UID" && "$account_home" == "$INSTALL_HOME" ]] || fail 'Account and HOME disagree. Run as the intended user or specify ZSHCFG_HOME for staging.'
fi
if [[ "$SKIP_DEPS" != true || ( "$NO_CHSH" != true && "$CONFIG_HOME" == "$INSTALL_HOME" ) ]]; then
  [[ "$(uname -s)" == Linux ]] || fail 'Run the installer in Linux or WSL.'
  authorize
fi
export GIT_TERMINAL_PROMPT=0
ui_header
mode=automatic
if [[ "$SAFE" == true ]]; then mode=safe; fi
ui_target "$INSTALL_USER" "$CONFIG_HOME" "$mode"
as_user mkdir -p -- "$CONFIG_HOME/.local/state/zshcfg"
if command -v flock >/dev/null; then
  exec 7< "$CONFIG_HOME/.local/state/zshcfg"
  flock -n 7 || fail 'Another installation is in progress.'
fi
TARGET_LOG="$CONFIG_HOME/.local/state/zshcfg/install-$STAMP.log"
LOG_FILE="$TARGET_LOG"
if (( EUID == 0 && INSTALL_UID != 0 )); then
  ADMIN_LOG_DIR="$(mktemp -d /tmp/pvtcfg-log.XXXXXXXX)"
  LOG_FILE="$ADMIN_LOG_DIR/install.log"
fi
(umask 077; set -o noclobber; : > "$LOG_FILE")
ui_open "$LOG_FILE" "$TARGET_LOG"
{
  if [[ "$SKIP_DEPS" != true ]]; then install_dependencies
  else for index in 0 1 2 3 4; do ui_skip "$index"; done; fi
  CHECKOUT_STATE=skipped
  if [[ "$TOOLS_READY" == true ]]; then
    ui_begin 5 animate
    command -v git >/dev/null || fail 'Git is required to deploy the configuration.'
    command -v zsh >/dev/null || fail 'Zsh is required to deploy the configuration.'
    CHECKOUT_STATE=done CHECKOUT_DETAIL='Checkout validated'
    prepare_repo
    ui_end "$CHECKOUT_STATE" "$CHECKOUT_DETAIL"
  else ui_skip 5 'Needs Zsh and Git'; fi
  if [[ "$CHECKOUT_STATE" != skipped && "$COMPONENTS_READY" == true ]]; then
    ui_begin 6 animate
    DEPLOY_STATE=done DEPLOY_DETAIL=''
    activate_config
    ui_end "$DEPLOY_STATE" "$DEPLOY_DETAIL"
  else ui_skip 6 'Prerequisite declined'; fi
  if [[ "$CONFIG_READY" == true ]]; then
    ui_begin 7 animate
    LOGIN_DETAIL=''
    offer_default_shell
    if [[ "$LOGIN_OUTCOME" == warning ]]; then PARTIAL=true; fi
    ui_end "$LOGIN_OUTCOME" "$LOGIN_DETAIL"
  else ui_skip 7 'Configuration skipped'; fi
} >> "$LOG_FILE" 2>&1
publish_admin_log || PARTIAL=true
ui_summary 0 ${BACKUPS[@]+"${BACKUPS[@]}"}
if [[ -t 3 ]]; then show_font_hint; fi
