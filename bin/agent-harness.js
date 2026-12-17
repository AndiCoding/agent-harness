#!/usr/bin/env node
// Thin CLI over the harness scripts. No dependencies; needs bash, git and jq.
'use strict';
const { spawnSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const pkg = path.resolve(__dirname, '..');
const version = fs.readFileSync(path.join(pkg, '.agents', 'VERSION'), 'utf8').trim();
const [cmd, ...rest] = process.argv.slice(2);

// Commands other than init run the harness of the repo you are in (found from the current folder up).
function repoRoot() {
  for (let d = process.cwd(); ; d = path.dirname(d)) {
    if (fs.existsSync(path.join(d, '.agents', 'bin', 'selftest'))) return d;
    if (path.dirname(d) === d) return null;
  }
}
function run(file, args, cwd) {
  const r = spawnSync('bash', [file, ...args], { stdio: 'inherit', cwd });
  if (r.error) { console.log(`STATUS: NO_BASH ${r.error.code} (on Windows use Git Bash or WSL)`); process.exit(2); }
  return r.status === null ? 1 : r.status;
}
const usage = `agent-harness ${version}
  init [dir] [--dry-run | --upgrade | --no-setup]   install or upgrade the harness in a git repo
  test                                              selftest + lint of the harness in this repo
  setup [--force-hooks]                             git hooks and .claude links (idempotent)
  <script> [args]                                   any .agents/bin script: check, lint, triage, gate-check, git-task, ...
  version | help
Every command ends with STATUS: <CODE>.`;

if (!cmd || cmd === 'help' || cmd === '--help' || cmd === '-h') { console.log(usage); process.exit(0); }
if (cmd === 'version' || cmd === '--version' || cmd === '-v') { console.log(version); process.exit(0); }

if (cmd === 'init') {
  const flags = rest.filter((a) => a.startsWith('--'));
  const dirs = rest.filter((a) => !a.startsWith('--'));
  process.exit(run(path.join(pkg, '.agents', 'bin', 'harness-install'), [path.resolve(dirs[0] || process.cwd()), ...flags]));
}

const root = repoRoot();
if (!root) { console.log('STATUS: NO_HARNESS (run: npx agent-harness init)'); process.exit(1); }
const bin = path.join(root, '.agents', 'bin');
if (cmd === 'test') {
  const a = run(path.join(bin, 'selftest'), [], root);
  const b = run(path.join(bin, 'lint'), [], root);
  process.exit(a || b);
}
if (cmd === 'setup') process.exit(run(path.join(root, '.agents', 'setup'), rest, root));
const script = path.join(bin, cmd);
if (/^[\w.-]+$/.test(cmd) && fs.existsSync(script) && fs.statSync(script).isFile()) process.exit(run(script, rest, root));
console.log(`STATUS: USAGE unknown command '${cmd}'\n\n${usage}`);
process.exit(2);
