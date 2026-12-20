# playground

Draft new multi-step commands here (a simple one-off command just asks each time and needs no script; a destructive script goes in `policy.askScripts`). A draft is promoted to `.agents/bin/` once it:

1. starts with the four header lines `# usage:`, `# what:` (what it does; when to use it), `# output:`, `# verify:`,
2. prints stable output (no colors, no timestamps in the summary, sorted lists),
3. ends with one line `STATUS: <CODE> [detail]` and exits 0 for OK_* codes, 1 for outcomes that need action, 2 for usage errors,
4. has its CODEs and their next steps in a skill table (`git`, `checks`, or a new one),
5. has a test in `.agents/tests/test_<name>.sh` that `.agents/bin/selftest` runs.

Then delete the draft. Nothing in this folder is listed by `.agents/bin/help`.
