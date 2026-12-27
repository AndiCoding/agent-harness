# <ISSUE> plan
Scope: <what is in, what is out>

## M1. <what the user can do when this is done>
Try: <how to see it work: open, tap, run>

### 1. <small task, one commit>
- after: none
- files: `path/to/file.ext:42` <what changes there>; one line per file, with the line to start at (a new file: `:1`), tests too
- change:
  ```
  <snippet or the exact change>
  ```
- test: <the test to write or run first, and what it should show>
- verify: .agents/bin/check <target>
- agent: coder
