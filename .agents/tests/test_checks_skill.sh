#!/usr/bin/env bash
# The checks skill's table stays in step with the scripts: every status code a covered script prints is in the table, and so is every gate-check mode.
. "$(dirname "$0")/lib.sh"; mkrepo
s=$(cat .agents/skills/checks/SKILL.md)
for b in check triage lint selftest gate-check board-cache work-gc repeats eval lane plan review design; do
  for c in $(grep -oE '(STATUS:|[^a-z]out) [A-Z_]+' ".agents/bin/$b" | sed 's/.* //' | sort -u); do
    contains "$b code $c is in the table" "$c" "$s"
  done
done
contains "gate-check 2 is in the table" 'gate-check <0\|2\|3\|4\|5>' "$s"
contains "gate-check artifacts is in the table" 'gate-check artifacts' "$s"
done_
