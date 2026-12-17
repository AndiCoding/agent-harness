# Contributing

Pull requests are welcome.

- Use Conventional Commits for commits and the PR title (`feat: …`, `fix(bin): …`). The commit-msg hook and CI check it.
- New commands start in `.agents/bin/playground/`, end with a `STATUS:` line and get a test in `.agents/tests/` before they move to `.agents/bin/`.
- `npm test` (selftest and lint) must pass. CI runs the same.
