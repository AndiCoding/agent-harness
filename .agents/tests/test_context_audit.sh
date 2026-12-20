#!/usr/bin/env bash
# bin/context-audit: sizes of what a session loads from disk (memory files, skill descriptions, MCP names) and what to turn off; read-only.
. "$(dirname "$0")/lib.sh"; mkrepo
export HOME="$T/home"; mkdir -p "$HOME/.claude/skills/mine"
skill() { mkdir -p "$1"; printf -- '---\nname: x\ndescription: %s\n---\nbody %s\n' "$(printf 'd%.0s' $(seq 1 "$2"))" "$(printf 'b%.0s' $(seq 1 5000))" > "$1/SKILL.md"; }
skill "$HOME/.claude/skills/mine" 100
P="$HOME/.claude/plugins/cache/shop/marketing/1.0.0"; mkdir -p "$P/.claude-plugin"; echo '{"name":"marketing"}' > "$P/.claude-plugin/plugin.json"
skill "$P/skills/a" 1500; skill "$P/skills/b" 1500
Q="$HOME/.claude/plugins/cache/shop/quiet/1.0.0"; mkdir -p "$Q/.claude-plugin"; echo '{"name":"quiet"}' > "$Q/.claude-plugin/plugin.json"; skill "$Q/skills/a" 3000
echo '{"enabledPlugins":{"quiet@shop":false}}' > "$HOME/.claude/settings.json"
jq -n --arg p "$T/repo" '{mcpServers:{context7:{},gcal:{}},projects:{($p):{mcpServers:{figma:{}}}}}' > "$HOME/.claude.json"
echo '{"mcpServers":{"github":{}}}' > .mcp.json
printf 'x%.0s' $(seq 1 400) > "$HOME/.claude/CLAUDE.md"
main=$(git rev-parse --path-format=absolute --git-common-dir); main=${main%/.git}
M="$HOME/.claude/projects/$(printf '%s' "$main" | sed 's#[^A-Za-z0-9]#-#g')/memory"; mkdir -p "$M"
for i in $(seq 1 300); do printf '%039d\n' "$i"; done > "$M/MEMORY.md"; echo topic > "$M/topic.md"
before=$(find . "$HOME" -type f | sort | xargs cksum)
out=$(.agents/bin/context-audit)
contains "memory file sized" "~100 memory  ~/.claude/CLAUDE.md" "$out"
contains "auto memory: only the first 200 lines count" "~2000 memory  auto memory MEMORY.md (2 files, loaded part)" "$out"
contains "suggests pruning auto memory" "suggest: auto memory is ~2000 tokens" "$out"
contains "AGENTS.md listed" "memory  $T/repo/AGENTS.md" "$out"
contains "plugin skills: descriptions only, not bodies" "~761 skills  plugin:marketing (2 skills)" "$out"
contains "user skills" "skills  user (1 skills)" "$out"
contains "project skills" "skills  project (" "$out"
check "plugin turned off is skipped" "" "$(printf '%s' "$out" | grep quiet)"
contains "mcp scopes" "? mcp     figma (local)" "$out"
contains "suggests the heavy plugin" "suggest: plugin:marketing loads ~761 tokens" "$out"
contains "suggests the unlisted server" "suggest: MCP server gcal (user) is not in" "$out"
check "recommended server not suggested" "" "$(printf '%s' "$out" | grep 'suggest: MCP server context7')"
contains "points to /context" "Run /context" "$out"
contains "status" "tokens measured, " "$(printf '%s' "$out" | tail -n 1)"
mkdir -p .claude; echo '{"autoMemoryEnabled":false}' > .claude/settings.local.json
check "auto memory turned off is skipped" "" "$(.agents/bin/context-audit | grep 'auto memory')"
rm .claude/settings.local.json
check "read-only" "$before" "$(find . "$HOME" -type f | sort | xargs cksum)"
done_
