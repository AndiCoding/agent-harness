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
  init [dir] [claude] [codex] [gemini] [antigravity] [--mode=committed|ignore|standard] [--owner=<login>] [--license=mit|none]
            [--dry-run | --no-setup]                first install; Claude only unless you name more. In a terminal it asks for the mode, the agents and where to save
            [--board=obsidian|linear|none ...]      with any connect flag it also runs connect with those flags
  connect [flags]                                   choose the board and where to save, the git author and Claude's write access; asks in a terminal
  doctor [--remote]                                 what is still missing in this project, with the command for each; changes nothing
  upgrade [dir] [--dry-run]                         update an installed harness; your files, and skills you edited, get a .new, never overwritten
  repair [--dry-run] [dir]                          check and fix what silently disables protection (hooks, links, git hooks, missing files); never changes your files or the version
  agents [claude,codex,...] [dir]                   show the agents this project uses; with a list, switch to them (same as migrate --agents=)
  migrate [--mode=<mode>] [--agents=<list>] [dir]   switch an installed repo to another mode or set of agents
  test                                              selftest + lint of the harness in this repo
  setup [--force-hooks]                             git hooks and .claude links (idempotent)
  <script> [args]                                   any .agents/bin script: check, lint, triage, gate-check, git-task, ...
  version | help
Every command ends with STATUS: <CODE>.`;

if (!cmd || cmd === 'help' || cmd === '--help' || cmd === '-h') { console.log(usage); process.exit(0); }
if (cmd === 'version' || cmd === '--version' || cmd === '-v') { console.log(version); process.exit(0); }

const MODES = `  1) committed  .agents/ + links, committed for the whole team (recommended)
  2) ignore     local only: kept out of git via .git/info/exclude, nothing to commit
  3) standard   committed, with real copies in .claude/skills and .claude/agents`;

function install(flags, dir) {
  process.exit(run(path.join(pkg, '.agents', 'bin', 'harness-install'), [dir, ...flags]));
}
// Flags for bin/connect, which runs in the new project after a first install (and asks there when nothing is given).
const isConnect = (a) => /^--(board|vault|project|area|team|author)=/.test(a) || a === '--create' || a === '--access';
function installAndConnect(flags, dir, connect, asks) {
  const board = connect.filter((a) => a.startsWith('--board='));
  const code = run(path.join(pkg, '.agents', 'bin', 'harness-install'), [dir, ...flags, ...board]);
  if (code || flags.includes('--dry-run')) process.exit(code);
  const bin = path.join(dir, '.agents', 'bin');
  if (!asks && !connect.length) process.exit(0);
  console.log('');
  const c = run(path.join(bin, 'connect'), connect, dir);
  console.log('');
  run(path.join(bin, 'doctor'), [], dir);
  console.log(c ? 'STATUS: INSTALLED_NOT_CONNECTED (run .agents/bin/connect again)' : 'STATUS: OK_INSTALLED');
  process.exit(c);
}
if (cmd === 'repair') {
  const dir = path.resolve(rest.filter((a) => !a.startsWith('--'))[0] || process.cwd());
  const bad = rest.filter((a) => a.startsWith('--') && a !== '--dry-run');
  if (bad.length) { console.log(`STATUS: USAGE repair [--dry-run] [dir] (unknown: ${bad.join(' ')})`); process.exit(2); }
  process.exit(run(path.join(pkg, '.agents', 'bin', 'repair'), ['--from', pkg, ...rest.filter((a) => a.startsWith('--')), dir]));
}
if (cmd === 'agents') {
  const isList = (a) => /^[a-z,]+$/i.test(a) && a.split(',').every((x) => ['claude', 'codex', 'gemini', 'antigravity'].includes(x.toLowerCase()));
  const list = rest.filter((a) => !a.startsWith('--') && isList(a))[0];
  const dir = path.resolve(rest.filter((a) => !a.startsWith('--') && a !== list)[0] || process.cwd());
  if (!fs.existsSync(path.join(dir, '.agents', 'VERSION'))) { console.log('STATUS: NO_HARNESS (install a release first: https://github.com/AndiCoding/agent-harness/releases)'); process.exit(1); }
  if (!list) process.exit(run(path.join(dir, '.agents', 'bin', 'agents'), [], dir));
  install([`--agents=${list.toLowerCase()}`], dir);
}
if (cmd === 'upgrade') {
  const dir = path.resolve(rest.filter((a) => !a.startsWith('--'))[0] || process.cwd());
  if (!fs.existsSync(path.join(dir, '.agents', 'VERSION'))) { console.log('STATUS: NO_HARNESS (install a release first: https://github.com/AndiCoding/agent-harness/releases)'); process.exit(1); }
  const bad = rest.filter((a) => a.startsWith('--') && !['--dry-run', '--no-setup'].includes(a));
  if (bad.length) { console.log(`STATUS: USAGE upgrade [dir] [--dry-run] (unknown: ${bad.join(' ')})`); process.exit(2); }
  install(['--upgrade', ...rest.filter((a) => a.startsWith('--'))], dir);
}
if (cmd === 'init' || cmd === 'migrate') {
  const AGENTS = ['claude', 'codex', 'gemini', 'antigravity'];
  const named = rest.filter((a) => AGENTS.includes(a.toLowerCase())).map((a) => a.toLowerCase());
  const connect = cmd === 'init' ? rest.filter(isConnect) : [];
  const flags = rest.filter((a) => a.startsWith('--') && !connect.includes(a));
  if (named.length) flags.push(`--agents=${named.join(',')}`);
  const dir = path.resolve(rest.filter((a) => !a.startsWith('--') && !AGENTS.includes(a.toLowerCase()))[0] || process.cwd());
  const hasMode = flags.some((f) => f.startsWith('--mode='));
  const installed = fs.existsSync(path.join(dir, '.agents', 'VERSION'));
  if (cmd === 'migrate') {
    if (!installed) { console.log('STATUS: NO_HARNESS (install a release first: https://github.com/AndiCoding/agent-harness/releases)'); process.exit(1); }
    if (!hasMode && !flags.some((f) => f.startsWith('--agents='))) { console.log(`STATUS: USAGE migrate needs --mode=... and/or --agents=...\n${MODES}`); process.exit(2); }
    install(flags, dir);
  }
  const hasAgents = flags.some((f) => f.startsWith('--agents='));
  // Prompts only for a bare `init` (or `init <dir>`) in a terminal; any agent name or flag means no questions.
  if (installed) { if (connect.length) console.log('note    the harness is already here; to connect it: .agents/bin/connect ' + connect.join(' ')); install(flags, dir); }
  if (!process.stdin.isTTY || named.length || flags.length || connect.length) installAndConnect(flags, dir, connect, false);
  const rl = require('readline').createInterface({ input: process.stdin, output: process.stdout });
  const lines = rl[Symbol.asyncIterator]();
  const ask = async (q) => { process.stdout.write(q); const r = await lines.next(); return r.done ? '' : r.value.trim(); };
  (async () => {
    const extra = [];
    if (!hasMode) {
      const m = { '': 'committed', 1: 'committed', 2: 'ignore', 3: 'standard' }[await ask(`Install mode:\n${MODES}\nChoose 1-3 [1]: `)];
      if (!m) { rl.close(); console.log('STATUS: USAGE choose 1, 2 or 3'); process.exit(2); }
      extra.push(`--mode=${m}`);
    }
    rl.close();
    if (!hasAgents) {
      const a = await pickAgents(AGENTS, ['claude']);
      if (a.length) extra.push(`--agents=${a.join(',')}`);
    }
    installAndConnect([...flags, ...extra], dir, connect, true);
  })();
} else main();

// Checkbox list: Claude is ticked, space ticks more. Nothing ticked means the default (Claude only).
function pickAgents(all, chosen) {
  return new Promise((resolve) => {
    const sel = new Set(chosen); let at = 0;
    const stdin = process.stdin; const out = process.stdout;
    const draw = (first) => {
      if (!first) out.write(`\x1b[${all.length}A`);
      all.forEach((a, i) => out.write(`\x1b[2K${i === at ? '>' : ' '} [${sel.has(a) ? 'x' : ' '}] ${a}\n`));
    };
    out.write('Agents you use (up/down to move, space to toggle, enter to confirm):\n'); draw(true);
    const onData = (chunk) => {
      for (const key of String(chunk).match(/\x1b\[[AB]|[\s\S]/g) || []) {
        if (key === '\x03') { stdin.setRawMode(false); process.exit(130); }
        if (key === '\r' || key === '\n') {
          stdin.setRawMode(false); stdin.pause(); stdin.removeListener('data', onData);
          return resolve(all.filter((a) => sel.has(a)));
        }
        if (key === ' ') { if (sel.has(all[at])) sel.delete(all[at]); else sel.add(all[at]); }
        if (key === '\x1b[A' || key === 'k') at = (at + all.length - 1) % all.length;
        if (key === '\x1b[B' || key === 'j') at = (at + 1) % all.length;
      }
      draw(false);
    };
    stdin.setRawMode(true); stdin.resume(); stdin.on('data', onData);
  });
}

function main() {

const root = repoRoot();
if (!root) { console.log('STATUS: NO_HARNESS (install a release first: https://github.com/AndiCoding/agent-harness/releases)'); process.exit(1); }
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
}
