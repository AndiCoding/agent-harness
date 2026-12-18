# Releasing

1. Merge the changes to `main` through PRs. Update `CHANGELOG.md`, `.agents/VERSION` and `package.json` (lint checks they agree).
2. Try it in a project from `main`: `npx github:AndiCoding/agent-harness init` or `upgrade --dry-run`.
3. With the owner's yes: tag `vX.Y.Z` on main and publish a GitHub release with the changelog section as notes. CI runs `.agents/bin/lint` with `RELEASE_TAG` set, so a tag that differs from `.agents/VERSION` fails.
4. Users install and upgrade with `npx github:AndiCoding/agent-harness#vX.Y.Z ...`; the CLI uses the files of that tag (`bin/harness-install` copies from its own checkout).
