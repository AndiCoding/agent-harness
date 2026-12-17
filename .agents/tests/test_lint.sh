#!/usr/bin/env bash
# bin/lint: passes on the template, catches a missing header and bad JSON.
. "$(dirname "$0")/lib.sh"; mkrepo
cp -R "$SRC/.claude" "$SRC/.gemini" . 2>/dev/null
for l in skills agents; do [ -L .claude/$l ] || { rm -f .claude/$l; ln -s ../.agents/$l .claude/$l; }; done
check "template clean" "STATUS: OK" "$(.agents/bin/lint | tail -n1)"
printf '#!/usr/bin/env bash\necho hi\n' > .agents/bin/nohdr; chmod +x .agents/bin/nohdr
contains "missing header" "missing '# usage:' header" "$(.agents/bin/lint)"
rm .agents/bin/nohdr; echo '{' > .gemini/settings.json
contains "bad json" "invalid JSON: .gemini/settings.json" "$(.agents/bin/lint)"
done_
