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
