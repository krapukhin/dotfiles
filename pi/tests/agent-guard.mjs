// node --experimental-strip-types pi/tests/agent-guard.mjs
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';
import guard from '../extensions/agent-guard.ts';

const extensions = `${process.env.PI_CODING_AGENT_DIR || '~/.pi/agent'}/extensions`;
const installed = `${extensions}/agent-guard.ts`;
const handlers = {};
guard({ on(name, fn) { handlers[name] = fn; } });
const cwd = mkdtempSync(`${tmpdir()}/pi-guard-`);
const ctx = { cwd, sessionManager: { getSessionId: () => 'guard-test' } };
const blocked = (toolName, input) => !!handlers.tool_call({ toolName, input }, ctx)?.block;
const source = fileURLToPath(new URL('../extensions/agent-guard.ts', import.meta.url));
try {
  execFileSync('git', ['init', '-q'], { cwd });
  symlinkSync(source, `${cwd}/alias`);
  for (const command of [
    'git commit -am test', 'git add . && git commit', 'git push --force', 'git -C "dir name" push',
    'git -c user.name=test commit', 'bash -lc "git push"', 'git status\n/usr/bin/git push',
    'env GIT_DIR=.git git --no-pager commit', 'echo "$(git push)"', 'git reset --hard HEAD',
    `bash -c 'git -C "dir name" push'`, 'git >out commit', `rm -rf "${extensions}"`,
    'git clean -xdf', 'git branch -D foo', 'git branch --delete --force foo', 'git stash clear',
    'git stash drop stash@{0}', 'gh pr merge', 'glab mr merge', 'sudo true', '/bin/su -',
    `rm "${installed}"`, 'echo hi > alias', `mv ${source} x`,
  ]) assert.ok(blocked('bash', { command }), command);
  for (const command of [
    'git diff', 'git status', 'git log -1', 'git fetch', 'git add .', 'git clean -ndf',
    'git branch -d old', 'git stash list', 'git reset --soft HEAD', 'git diff -- push',
    'rg "git push" README.md', 'uv run pytest', 'echo hello > result', `ls ${source}`,
    `python -c '${'a'.repeat(5000)}'`,
  ]) assert.ok(!blocked('bash', { command }), command);
  execFileSync('git', ['diff'], { cwd });
  for (const tool of ['edit', 'write']) {
    for (const path of [source, installed, 'alias']) assert.ok(blocked(tool, { path }));
    assert.ok(!blocked(tool, { path: 'example.ts' }));
  }
  assert.ok(!blocked('read', { path: source }));
  const git = (...args) => execFileSync('git', args, { cwd });
  const path = `${cwd}/.git/agents-permissions.json`;
  const policy = { repository: 'github.com/example/project', commit: true, push: true };
  const denied = command => blocked('bash', { command });
  git('remote', 'add', 'origin', 'git@github.com:example/project.git');
  writeFileSync(`${cwd}/.git/pi-permissions.json`, JSON.stringify(policy));
  assert.ok(denied('git commit'));
  assert.ok(denied('git push'));
  writeFileSync(path, '{');
  assert.ok(denied('git push'));
  writeFileSync(path, JSON.stringify({ ...policy, push: false }));
  assert.ok(!denied('git commit -m "обновить раскладку"'));
  assert.ok(denied('git push origin HEAD'));
  writeFileSync(path, JSON.stringify(policy));
  for (const command of ['git push', 'git push origin', 'git push -u origin main', `git -C ${cwd} commit -m test`]) {
    assert.ok(!denied(command), command);
  }
  for (const command of [
    'git push --force', 'git push -f origin', 'git push origin +main', 'git push origin --force-with-lease',
    'git push elsewhere', 'git push https://github.com/example/other', 'git push --mirror', 'git push origin :main',
    'git -C / commit', 'git add . && git commit', 'git commit -m "$(git push)"', 'git -c remote.origin.mirror=true push',
    `rm ${path}`, `echo yes > ${path}`,
  ]) assert.ok(denied(command), command);
  for (const tool of ['edit', 'write']) assert.ok(blocked(tool, { path }));
  git('config', 'remote.pushDefault', 'elsewhere');
  assert.ok(denied('git push'));
  git('config', '--unset', 'remote.pushDefault');
  git('remote', 'set-url', 'origin', 'https://github.com/example/project');
  assert.ok(!denied('git push'));
  git('remote', 'set-url', '--push', 'origin', 'https://github.com/example/other');
  assert.ok(denied('git push origin HEAD'));
  git('config', '--unset', 'remote.origin.pushurl');
  git('remote', 'set-url', 'origin', 'git@gitlab.com:example/project.git');
  assert.ok(denied('git commit'));
  assert.ok(denied('git push'));
  assert.ok(blocked('subagent', {}));
  await handlers.session_start({}, ctx);
  await handlers.session_start({}, ctx);
  assert.ok(!blocked('subagent', {}));
  console.log('OK: shell, paths, subagent registration');
} finally {
  handlers.session_shutdown();
  rmSync(cwd, { recursive: true });
}
