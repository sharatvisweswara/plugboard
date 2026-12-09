#!/bin/sh
# Print a repository's diva adapter files for one skill, so the skill's
# dynamic context injection can place them in the skill content at load time.
#
# Usage: load-adapter.sh <project-dir> <skill>
#
# Prints .claude/diva/common.md, then .claude/diva/<skill>.md, each under a
# heading. A missing file prints a NO_ADAPTER marker instead. Always exits 0:
# a failing injection command aborts the whole skill invocation, and a repo
# without adapters is a normal case, not an error.

project_dir=${1:-.}
skill=${2:-}
adapter_dir="$project_dir/.claude/diva"

print_adapter() {
  label=$1
  file=$2
  if [ -f "$file" ]; then
    printf '### Adapter: %s (%s)\n\n' "$label" "$file"
    cat "$file"
    printf '\n\n'
  else
    printf '### Adapter: %s\n\nNO_ADAPTER: %s not found. Use the defaults this skill states. The operator can run /diva:init to create adapters.\n\n' "$label" "$file"
  fi
}

print_adapter "common" "$adapter_dir/common.md"
if [ -n "$skill" ]; then
  print_adapter "$skill" "$adapter_dir/$skill.md"
fi
exit 0
