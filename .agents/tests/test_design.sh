#!/usr/bin/env bash
# bin/design: off by default, a pinned version, a port that is the same for the canvas and the agent's tools. npx and node are stand-ins: nothing is downloaded.
. "$(dirname "$0")/lib.sh"; mkrepo
jq '.design.easel = {on:false,version:"0.6.2",port:0}' .agents/harness.json > x && mv x .agents/harness.json
mkdir -p "$T/bin" docs/design
cat > "$T/bin/npx" <<'N'
#!/usr/bin/env bash
echo "$* check=${EASEL_NO_UPDATE_CHECK:-}" >> "$NPX_LOG"
[ -z "${NPX_FAIL:-}" ] || { echo "$NPX_FAIL"; exit 1; }
while [ $# -gt 0 ]; do [ "$1" = --port ] && p=$2; shift; done
printf '{\n  "running": true,\n  "port": %s\n}\n' "${NPX_PORT:-$p}"
N
printf '#!/usr/bin/env bash\necho "${NODE_MAJOR:-22}"\n' > "$T/bin/node"; chmod +x "$T/bin/npx" "$T/bin/node"
export PATH="$T/bin:$PATH" NPX_LOG="$T/npx.log"; : > "$NPX_LOG"
d() { .agents/bin/design "$@" 2>&1; }
last() { d "$@" | tail -n 1; }

check "off" "STATUS: OFF" "$(last)"
check "open while off" "STATUS: OFF" "$(last open)"
check "mcp while off fails, nothing on standard output" "1" "$(.agents/bin/design mcp 2>/dev/null; echo $?)"
check "nothing ran" "" "$(cat "$NPX_LOG")"
check "path while off" "docs/design/ABC-1" "$(d path ABC-1 | head -n 1)"
check "on" "STATUS: OK" "$(last on)"
check "path while on" "docs/design/screens/ABC-1" "$(d path ABC-1 | head -n 1)"
mkdir -p docs/design/ABC-2; touch docs/design/ABC-2/mockup.html
check "an existing mockup keeps its place" "docs/design/ABC-2" "$(d path ABC-2 | head -n 1)"
for p in "" "../x" "a b"; do contains "bad issue [$p]" "STATUS: USAGE" "$(d path "$p")"; done

out=$(d open); check "open" "STATUS: OK" "$(printf '%s\n' "$out" | tail -n 1)"
port=$(printf '%s\n' "$out" | sed -n 's#^http://localhost:##p')
contains "pinned, on its port, no update check" "easel-canvas@0.6.2 up --no-open --json --dir $PWD/docs/design --port $port check=1" "$(cat "$NPX_LOG")"
.agents/bin/design mcp >/dev/null; contains "agents get the same port" "easel-canvas@0.6.2 easel-mcp --port $port" "$(tail -n 1 "$NPX_LOG")"
check "port taken" "STATUS: PORT_BUSY $port" "$(NPX_PORT=1 last open)"
check "port taken by another program" "STATUS: PORT_BUSY $port" "$(NPX_FAIL="Port $port is already in use. Pick another" last open)"
check "failure" "STATUS: FAILED" "$(NPX_FAIL="npm error 404" last open)"
contains "sandbox" "your own terminal" "$(NPX_FAIL="Error: listen EPERM: operation not permitted" d open)"
check "old node" "STATUS: NO_NODE" "$(NODE_MAJOR=18 last open)"

# it starts a package from the internet, so the user decides
for m in attended unattended; do check "$m: design on asks" "ask" "$(export HARNESS_MODE=$m; decision "$(hook command-policy.sh "$(bashcall ".agents/bin/design on")")")"; done

# worktrees that link to one folder share a port; separate folders do not
mkdir "$T/vault"; rm -r docs/design; ln -s "$T/vault" docs/design; mkdir -p "$T/w/docs" "$T/o/docs/design"; ln -s "$T/vault" "$T/w/docs/design"; cp -R .agents "$T/w/"; cp -R .agents "$T/o/"
one=$(d | head -n 1)
check "same vault folder, same port" "$one" "$(HARNESS_ROOT="$T/w" .agents/bin/design | head -n 1)"
check "another folder, another port" "no" "$([ "$one" = "$(HARNESS_ROOT="$T/o" .agents/bin/design | head -n 1)" ] && echo yes || echo no)"
jq '.design.easel.port = 5123' .agents/harness.json > x && mv x .agents/harness.json
contains "a port of your own" "localhost:5123" "$(d)"
for v in latest "0.6.2; id" ""; do jq --arg v "$v" '.design.easel.version = $v' .agents/harness.json > x && mv x .agents/harness.json; contains "version [$v] refused" "STATUS: USAGE" "$(d open)"; contains "and not OK [$v]" "STATUS: USAGE" "$(d)"; done
rm docs/design; jq '.design.easel.version = "0.6.2"' .agents/harness.json > x && mv x .agents/harness.json
check "no design folder" "STATUS: NO_DESIGN" "$(last open)"
check "off again" "STATUS: OFF" "$(last off)"
git init -q "$T/main"; mkdir -p "$T/main/docs/design/screens/ABC-3"; cp -R .agents "$T/main/"; touch "$T/main/docs/design/screens/ABC-3/a.html"
check "off, but its mockup is in screens" "docs/design/screens/ABC-3" "$(HARNESS_ROOT="$T/main" .agents/bin/design path ABC-3 | head -n 1)"
# the canvas must not depend on the worktree that started it
rm -r "$T/main/docs/design"; ln -s "$T/vault" "$T/main/docs/design"; cd "$T/main" && git config user.email t@example.com && git config user.name t && git commit -q --allow-empty -m x && git worktree add -q "$T/wt" 2>/dev/null
mkdir -p "$T/wt/docs"; cp -R .agents "$T/wt/"; ln -s "$T/vault" "$T/wt/docs/design"; HARNESS_ROOT="$T/wt" .agents/bin/design on >/dev/null
HARNESS_ROOT="$T/wt" .agents/bin/design open >/dev/null; contains "started through the main checkout" "--dir $(pwd -P)/docs/design " "$(tail -n 1 "$NPX_LOG")"
rm docs/design; HARNESS_ROOT="$T/wt" .agents/bin/design open >/dev/null; contains "or the folder itself" "--dir $(cd "$T/vault" && pwd -P) " "$(tail -n 1 "$NPX_LOG")"
cd "$T/repo" || exit 1
# a project from before the setting
jq 'del(.design.easel)' .agents/harness.json > x && mv x .agents/harness.json
check "missing setting is off" "STATUS: OFF" "$(last)"
last on >/dev/null; contains "turned on with the version" "easel-canvas 0.6.2" "$(d)"
done_
