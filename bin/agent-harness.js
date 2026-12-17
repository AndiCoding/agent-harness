#!/usr/bin/env node
// Thin CLI over .agents/bin/harness-install. No dependencies; needs bash, git and jq.
'use strict';
const { spawnSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const pkg = path.resolve(__dirname, '..');
const version = fs.readFileSync(path.join(pkg, '.agents', 'VERSION'), 'utf8').trim();
const [cmd, ...rest] = process.argv.slice(2);
const usage = `agent-harness ${version}
usage: agent-harness init [dir] [--dry-run | --upgrade | --no-setup]
       agent-harness version
init copies the harness into a git repo (default: current folder), keeps files it did not install
(writes <file>.new beside them), and runs .agents/setup. Last line is STATUS: <CODE>.`;

if (cmd === 'version' || cmd === '--version' || cmd === '-v') { console.log(version); process.exit(0); }
if (cmd !== 'init') { console.log(usage); process.exit(cmd === undefined || cmd === 'help' || cmd === '--help' ? 0 : 2); }

const flags = rest.filter((a) => a.startsWith('--'));
const dirs = rest.filter((a) => !a.startsWith('--'));
const target = path.resolve(dirs[0] || process.cwd());
const r = spawnSync('bash', [path.join(pkg, '.agents', 'bin', 'harness-install'), target, ...flags], { stdio: 'inherit' });
if (r.error) { console.log(`STATUS: NO_BASH ${r.error.code} (install bash: on Windows use Git Bash or WSL)`); process.exit(2); }
process.exit(r.status === null ? 1 : r.status);
