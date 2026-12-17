#!/usr/bin/env node

// Cross-platform environment checker for digital-superman
// Outputs JSON to stdout, exit 0 if all ok, exit 1 if any check fails

import { execSync } from 'node:child_process';
import { existsSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import os from 'node:os';

const isWin = process.platform === 'win32';
const HOME = os.homedir();

const result = {
  node: { ok: false, version: '', error: '' },
  npm: { ok: false, version: '', error: '' },
  claude: { ok: false, version: '', error: '' },
  ...(isWin ? { gitbash: { ok: false, path: '', error: '' } } : {}),
};

// Check Node.js version (if we're running, node exists — just check version)
try {
  const ver = process.version;
  const major = parseInt(ver.replace('v', '').split('.')[0], 10);
  if (major >= 18) {
    result.node = { ok: true, version: ver, error: '' };
  } else {
    result.node = { ok: false, version: ver, error: `版本过低 (当前: ${ver})，需要 >= v18` };
  }
} catch (e) {
  result.node = { ok: false, version: '', error: '无法获取 Node.js 版本' };
}

// Check npm
try {
  const npmVer = execSync('npm -v', { stdio: 'pipe', encoding: 'utf-8', shell: true }).trim();
  result.npm = { ok: true, version: npmVer, error: '' };
} catch {
  result.npm = { ok: false, version: '', error: 'npm 未安装' };
}

// Check Claude CLI
try {
  const cmd = isWin ? 'claude.cmd --version' : 'claude --version';
  const claudeVer = execSync(cmd, { stdio: 'pipe', encoding: 'utf-8', shell: true }).trim();
  result.claude = { ok: true, version: claudeVer, error: '' };
} catch {
  result.claude = { ok: false, version: '', error: 'Claude CLI 未安装' };
}

// Check Git Bash on Windows
if (isWin) {
  const bashPath = findGitBash();
  if (bashPath) {
    result.gitbash = { ok: true, path: bashPath, error: '' };
  } else {
    result.gitbash = { ok: false, path: '', error: '未找到 Git Bash，Claude CLI 在 Windows 上需要 Git Bash' };
  }
}

// Output
const checks = [result.node.ok, result.npm.ok, result.claude.ok];
if (isWin && result.gitbash) checks.push(result.gitbash.ok);
const allOk = checks.every(Boolean);
console.log(JSON.stringify(result, null, 2));
process.exit(allOk ? 0 : 1);

// ─── Git Bash Detection ─────────────────────────────────

function findGitBash() {
  if (process.env.CLAUDE_CODE_GIT_BASH_PATH) {
    return process.env.CLAUDE_CODE_GIT_BASH_PATH;
  }

  const candidates = [
    join(process.env.ProgramFiles || 'C:\\Program Files', 'Git', 'bin', 'bash.exe'),
    join(process.env['ProgramFiles(x86)'] || 'C:\\Program Files (x86)', 'Git', 'bin', 'bash.exe'),
    join(process.env.ProgramFiles || 'C:\\Program Files', 'Git', 'usr', 'bin', 'bash.exe'),
    join(process.env['ProgramFiles(x86)'] || 'C:\\Program Files (x86)', 'Git', 'usr', 'bin', 'bash.exe'),
  ];

  try {
    const gitPath = execSync('where git', { stdio: 'pipe', encoding: 'utf-8', shell: true }).trim().split('\n')[0].trim();
    if (gitPath) {
      const gitDir = resolve(dirname(gitPath), '..');
      candidates.unshift(
        join(gitDir, 'bin', 'bash.exe'),
        join(gitDir, 'usr', 'bin', 'bash.exe'),
      );
    }
  } catch {
    // git not in PATH
  }

  for (const c of candidates) {
    if (existsSync(c)) return c;
  }
  return null;
}
