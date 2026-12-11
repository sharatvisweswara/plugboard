#!/bin/sh
# Print a repository's diva adapter files, so a skill's dynamic context
# injection can place them in the skill content at load time.
#
# Usage: load-adapter.sh <project-dir> [<skill>]
#
# With a skill: prints .claude/diva/common.md, then .claude/diva/<skill>.md,
# each under a heading. A missing file prints a NO_ADAPTER marker instead.
#
# Without a skill (used by /diva:init): prints common.md, then lists the
# per-skill adapter files that exist, so init can take stock without a
# misleading NO_ADAPTER marker for itself.
#
# Always exits 0: a failing injection command aborts the whole skill
# invocation, and a repo without adapters is a normal case, not an error.

project_dir=${1:-.}
skill=${2:-}
adapter_dir="$project_dir/.claude/diva"

print_adapter() {
  label=$1
  file=$2
  hint=$3
  if [ -f "$file" ]; then
    printf '### Adapter: %s (%s)\n\n' "$label" "$file"
    cat "$file"
    printf '\n\n'
  else
    printf '### Adapter: %s\n\nNO_ADAPTER: %s not found.%s\n\n' "$label" "$file" "$hint"
  fi
}

if [ -n "$skill" ]; then
  hint=' Use the defaults this skill states. The operator can run /diva:init to create adapters.'
  print_adapter "common" "$adapter_dir/common.md" "$hint"
  print_adapter "$skill" "$adapter_dir/$skill.md" "$hint"
  exit 0
fi

print_adapter "common" "$adapter_dir/common.md" ''
printf '### Per-skill adapters in %s\n\n' "$adapter_dir"
found=0
for file in "$adapter_dir"/*.md; do
  [ -f "$file" ] || continue
  [ "$(basename "$file")" = "common.md" ] && continue
  printf -- '- %s\n' "$(basename "$file")"
  found=1
done
[ "$found" -eq 0 ] && printf 'None.\n'
printf '\n'
exit 0
