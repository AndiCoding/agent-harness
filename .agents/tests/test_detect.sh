#!/usr/bin/env bash
# bin/detect: stack detection per build file, --apply adds only missing checks, --dependabot is valid and grouped.
. "$(dirname "$0")/lib.sh"
D="$SRC/.agents/bin/detect"
# Each test repo starts from this repo's harness.json without its checks, so a project's own checks never leak into the results.
mk() { rm -rf "$T/$1"; mkdir -p "$T/$1/.agents"; jq '.checks = {}' "$SRC/.agents/harness.json" > "$T/$1/.agents/harness.json"; }
mk none; check "none" "NONE" "$("$D" "$T/none" | tail -n1 | cut -d' ' -f2)"
for s in "gradle:build.gradle.kts" "gradle:gradlew" "npm:package.json" "python:pyproject.toml" "python:requirements.txt" "cargo:Cargo.toml" "go:go.mod" "swiftpm:Package.swift"; do
  mk one; touch "$T/one/${s#*:}"; check "detect ${s#*:}" "STATUS: OK ${s%%:*}" "$("$D" "$T/one" | tail -n1)"
done
mk x; mkdir -p "$T/x/ios/App.xcodeproj/project.xcworkspace"; check "xcode nested once" "stack xcode ios/App.xcodeproj" "$("$D" "$T/x" | head -n1)"
mk a; touch "$T/a/gradlew" "$T/a/go.mod" "$T/a/pnpm-lock.yaml"; echo '{"scripts":{"test":"echo \"Error: no test specified\" && exit 1","lint":"eslint ."}}' > "$T/a/package.json"
J="$T/a/.agents/harness.json"
jq '.checks.own = {stage:"commit",os:"any",cmd:"./own"}' "$J" > "$J.t" && mv "$J.t" "$J"
out=$("$D" --apply "$T/a")
check "apply status" "STATUS: OK gradle npm go" "$(printf '%s' "$out" | tail -n1)"
check "gradle cmd" "./gradlew -q check" "$(jq -r '.checks["gradle-check"].cmd' "$J")"
check "pnpm lint" "pnpm run lint --silent" "$(jq -r '.checks["npm-lint"].cmd' "$J")"
check "default npm test skipped" "null" "$(jq -r '.checks["npm-test"]' "$J")"
check "go test stage" "commit" "$(jq -r '.checks["go-test"].stage' "$J")"
check "own check kept" "./own" "$(jq -r '.checks.own.cmd' "$J")"
jq '.checks["go-test"].cmd = "mine"' "$J" > "$J.t" && mv "$J.t" "$J"
check "apply again adds nothing" "0" "$("$D" --apply "$T/a" | grep -c '^added')"
check "never overwrites" "mine" "$(jq -r '.checks["go-test"].cmd' "$J")"
mk xc; mkdir -p "$T/xc/App.xcodeproj"; "$D" --apply "$T/xc" >/dev/null
check "xcode check disabled" "macos" "$(jq -r '.checks["_xcode-test"].os' "$T/xc/.agents/harness.json")"
check "list skips disabled" "" "$(HARNESS_ROOT="$T/xc" "$SRC/.agents/bin/check" --list | grep xcode)"
dep=$("$D" --dependabot "$T/a")
check "dependabot ecosystems" "github-actions gradle npm gomod" "$(printf '%s\n' "$dep" | sed -n 's/^  - package-ecosystem: //p' | tr '\n' ' ' | sed 's/ $//')"
check "dependabot groups" "4" "$(printf '%s\n' "$dep" | grep -c 'patterns: \["\*"\]')"
if command -v python3 >/dev/null 2>&1 && python3 -c 'import yaml' 2>/dev/null; then
  check "dependabot yaml" "ok" "$(printf '%s\n' "$dep" | python3 -c 'import sys,yaml; d=yaml.safe_load(sys.stdin); print("ok" if d["version"]==2 and len(d["updates"])==4 else "bad")')"
fi
# --mcp: signals from stack, git remote, web deps and board provider; commands only for the selected agents
mk m; git -C "$T/m" init -q; git -C "$T/m" remote add origin https://github.com/o/r.git
mkdir -p "$T/m/App.xcodeproj"; echo '{"dependencies":{"react":"19"}}' > "$T/m/package.json"
printf 'provider: linear   # one of\n' > "$T/m/.agents/board.md"; echo claude,codex > "$T/m/.agents/CLIENTS"
out=$("$D" --mcp "$T/m")
check "mcp status" "STATUS: OK chrome-devtools context7 github linear playwright xcode" "$(printf '%s\n' "$out" | tail -n1)"
contains "github token by env name" 'Bearer $GITHUB_PAT_TOKEN' "$out"
contains "codex env var" "--bearer-token-env-var GITHUB_PAT_TOKEN" "$out"
contains "stdio claude" "claude mcp add xcode -- xcrun mcpbridge" "$out"
contains "relative call works" "STATUS: OK" "$(cd "$SRC" && .agents/bin/detect --mcp "$T/m" | tail -n1)"
contains "global context7" "claude mcp add --scope user --transport http context7" "$out"
echo claude,gemini > "$T/m/.agents/CLIENTS"
contains "gemini token user scope" "gemini mcp add -s user -t http -H" "$("$D" --mcp "$T/m")"
echo claude,codex > "$T/m/.agents/CLIENTS"
check "no gemini lines" "0" "$(printf '%s\n' "$out" | grep -c '^  gemini')"
mkdir -p "$T/m/gradle"; echo 'sentry = { id = "io.sentry.android.gradle" }' > "$T/m/gradle/libs.versions.toml"
contains "sentry from gradle catalog" "mcp sentry (sentry)" "$("$D" --mcp "$T/m")"
mk m2; check "mcp default only docs" "STATUS: OK context7" "$("$D" --mcp "$T/m2" | tail -n1)"
contains "gemini user scope" "gemini mcp add -s user -t http context7" "$("$D" --mcp "$T/m2")"
check "easel off" "" "$("$D" --mcp "$T/m2" | grep easel)"; echo '{"design":{"easel":{"on":true}}}' > "$T/m2/.agents/harness.json"
contains "easel on" "claude mcp add easel -- .agents/bin/design mcp" "$("$D" --mcp "$T/m2")"
echo codex > "$T/m2/.agents/CLIENTS"; check "no project script in a config all projects read" "0" "$("$D" --mcp "$T/m2" | grep -c 'mcp add easel')"
check "catalog valid" "ok" "$(jq -e '.servers | to_entries | all(.value.when and .value.why and (.value.url or .value.cmd))' "$SRC/.agents/mcp.json" >/dev/null && echo ok)"
check "no secret values in catalog" "0" "$(grep -cE 'ghp_|github_pat_|Bearer [A-Za-z0-9_-]{12,}' "$SRC/.agents/mcp.json")"
done_
