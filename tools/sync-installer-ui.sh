#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
installer="$root/install.sh"
source_file="$root/lib/ui.sh"
begin='# BEGIN GENERATED UI'
end='# END GENERATED UI'

check=false
case "${1:-}" in
  '') ;;
  --check) check=true ;;
  *) printf 'Usage: bash tools/sync-installer-ui.sh [--check]\n' >&2; exit 2 ;;
esac

if [[ ! -r "$source_file" || ! -r "$installer" ]]; then
  printf 'Cannot read the installer or its UI source.\n' >&2
  exit 1
fi
# A NUL-delimited read preserves every trailing newline in these text files.
IFS= read -r -d '' source_ui < "$source_file" || true
IFS= read -r -d '' original < "$installer" || true
if [[ "$source_ui" != *$'\n' ]]; then
  printf 'The installer UI source must end with a newline.\n' >&2
  exit 1
fi
case "$original" in
  *"$begin"$'\n'*"$end"*) ;;
  *) printf 'Installer UI markers are missing.\n' >&2; exit 1 ;;
esac
prefix="${original%%"$begin"$'\n'*}"
suffix="${original#*"$end"}"
printf -v generated '%s%s\n%s%s%s' "$prefix" "$begin" "$source_ui" "$end" "$suffix"
if [[ "$check" == true ]]; then
  if [[ "$original" != "$generated" ]]; then
    printf 'Embedded installer UI differs. Run bash tools/sync-installer-ui.sh.\n' >&2
    exit 1
  fi
elif [[ "$original" != "$generated" ]]; then
  printf '%s' "$generated" > "$installer"
fi
