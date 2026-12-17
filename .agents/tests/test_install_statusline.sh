#!/usr/bin/env bash
# bin/install-statusline: dry run changes nothing; --apply copies script, sets statusLine, keeps other settings + .bak.
. "$(dirname "$0")/lib.sh"; mkrepo
export CLAUDE_CONFIG_DIR="$T/claude"; mkdir -p "$CLAUDE_CONFIG_DIR"
echo '{"model":"opus"}' > "$CLAUDE_CONFIG_DIR/settings.json"
contains "dry run" "dry run" "$(.agents/bin/install-statusline)"
check "unchanged" '{"model":"opus"}' "$(jq -c . "$CLAUDE_CONFIG_DIR/settings.json")"
.agents/bin/install-statusline --apply >/dev/null
check "statusLine set" "$CLAUDE_CONFIG_DIR/statusline.sh" "$(jq -r .statusLine.command "$CLAUDE_CONFIG_DIR/settings.json")"
check "kept model" "opus" "$(jq -r .model "$CLAUDE_CONFIG_DIR/settings.json")"
check "backup" '{"model":"opus"}' "$(jq -c . "$CLAUDE_CONFIG_DIR/settings.json.bak")"
check "script copied" "yes" "$([ -x "$CLAUDE_CONFIG_DIR/statusline.sh" ] && echo yes)"
done_
