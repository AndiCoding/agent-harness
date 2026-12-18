#!/usr/bin/env bash
# bin/lint: passes on the template, catches a missing header and bad JSON.
. "$(dirname "$0")/lib.sh"; mkrepo
copy_clients
check "template clean" "STATUS: OK" "$(.agents/bin/lint | tail -n1)"
printf '#!/usr/bin/env bash\necho hi\n' > .agents/bin/nohdr; chmod +x .agents/bin/nohdr
contains "missing header" "missing '# usage:' header" "$(.agents/bin/lint)"
rm .agents/bin/nohdr; mkdir -p .gemini; echo '{' > .gemini/settings.json
contains "bad json" "invalid JSON: .gemini/settings.json" "$(.agents/bin/lint)"
rm -f .gemini/settings.json
v=$(cat .agents/VERSION)
check "tag matches" "STATUS: OK" "$(RELEASE_TAG=v$v .agents/bin/lint | tail -n1)"
contains "tag mismatch" "tag v9.9.9 != .agents/VERSION" "$(RELEASE_TAG=v9.9.9 .agents/bin/lint)"
if [ -f package.json ]; then jq '.version = "9.9.9"' package.json > x && mv x package.json; contains "package.json mismatch" "package.json version != .agents/VERSION" "$(.agents/bin/lint)"; fi
done_
