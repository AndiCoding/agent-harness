# Public repositories

Extra commit checks for a repository everyone can read.

A public repository shows your commit history to everyone, so the git hooks can check more. Switch it on in `.agents/harness.json` (off by default; after an upgrade, copy the key over from `harness.json.new`):

```json
"publicRepo": { "enabled": true, "issuePattern": "" }
```

Each commit then needs:

- a GitHub no-reply address as author and committer (GitHub > Settings > Emails shows yours)
- no `/Users/<name>` or `/home/<name>` path in added lines; `public-ok: <reason>` on the line allows one
- a message without `Co-authored-by:` lines, "Generated with" lines or issue ids. By default an id is anything like `ABC-123` except common names such as `UTF-8` and `SHA-256`; set `issuePattern` (an extended regex) to your tracker's form
- `gitleaks` installed, and `jq` with a readable `harness.json`

Git hooks only see what you commit on your machine. They do not check the pull request title or description you write on GitHub (of the rules above, `git-task pr` checks the title only), edits made in the web interface, or a squash merge message. They are skipped with `--no-verify`, and `pre-commit` does not run on a clean merge or a rebase.

With an [Obsidian board](notes.md#tasks-in-an-obsidian-vault), private vault paths, vault links and text copied from the project's notes are also looked for in:

- added lines and new file names (`pre-commit`), commit messages (`commit-msg`) and pushed branch names (`pre-push`)
- the branch name, title and body file given to `git-task`
- the text and body files of `gh pr create|edit|comment|review|merge` and writing `gh api` calls that the agent runs

This is a safety net, not a guarantee. It does not find reworded or translated text, pieces under 40 characters or six words, binary files or tags. It does not see `gh` inside a script or `bash -c`, `gh` aliases, `gh pr create --fill`, `--web`, `--editor`, `--template` or `--recover`, shell variables in `--body` or `--title`, a relative body file after `cd`, `gh issue` or `gh release` text, `curl`, MCP tools, or the browser. A push does not rescan commits made with `--no-verify`. When the vault cannot be reached, the notes are not compared (paths and links still are); the hooks and `git-task` say so, but for a `gh` command the warning is lost if the command needs approval anyway.
