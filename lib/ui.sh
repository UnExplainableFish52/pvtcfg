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
