#!/usr/bin/env node

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawn, execSync } from 'node:child_process';

// ─── Skill Home ─────────────────────────────────────────

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const SKILL_HOME = path.resolve(__dirname, '..');

// ─── AI Judge ───────────────────────────────────────────

const JUDGE_PROMPT = (msg) => `你是一个任务完成度判断助手。根据 AI 助手的最终回复，判断任务是否成功完成。

回复规则：
- 只输出 JSON，不要其他内容
- 格式: {"completed": true/false, "reason": "一句话说明"}

判断标准（按优先级从高到低）：

completed: true 的情况：
- 回复中包含"执行摘要"且列出了完成的文件修改（新建/修改文件列表）→ 任务成功
- 回复中包含"建议下一步"或"✅ 执行完成"等明确完成标志 → 任务成功
- 回复明确给出了代码修改、文件变更的结果汇总 → 任务成功
- 回复正常完成了用户的要求，内容完整无报错 → 任务成功

completed: false 的情况：
- 回复中提到需要权限审批、权限被拒绝、permission denied → 任务失败
- 回复中包含未解决的报错信息（如 Error、错误、失败、异常、traceback）→ 任务失败
- 回复中提到"无法完成""未能""不成功"→ 任务失败
- 回复内容表明任务被中断或只完成了部分 → 任务失败

AI 助手的最终回复：
---
${msg}
---`;

function judgeByAI(taskId, output, logFn) {
  const judgeStart = Date.now();
  const judgeModel = 'haiku';
  const judgePrompt = JUDGE_PROMPT(output);
  const judgeCmd = `${getClaudeCommand()} -p ${JSON.stringify(judgePrompt)} --model ${judgeModel} --output-format json --dangerously-skip-permissions`;
  logFn(taskId, 'JUDGE', `执行判断命令: ${judgeCmd}`);

  try {
    const result = execSync(
      `${getClaudeCommand()} -p ${JSON.stringify(judgePrompt)} --model ${judgeModel} --output-format json --dangerously-skip-permissions`,
      { encoding: 'utf-8', timeout: 300000, shell: true }
    );
    const judgeDuration = ((Date.now() - judgeStart) / 1000).toFixed(1);

    let text;
    try {
      const parsed = JSON.parse(result);
      text = parsed.result || result;
    } catch {
      text = result;
    }

    const match = text.match(/\{[\s\S]*?"completed"[\s\S]*?\}/);
    if (match) {
      try {
        const judge = JSON.parse(match[0]);
        return {
          completed: !!judge.completed,
          reason: judge.reason || '无原因',
          judgeDuration: `${judgeDuration}s`,
        };
      } catch {
        return { completed: false, reason: 'JSON 解析失败', judgeDuration: `${judgeDuration}s` };
      }
    }
    return { completed: false, reason: '无法提取判断结果', judgeDuration: `${judgeDuration}s` };
  } catch (err) {
    const judgeDuration = ((Date.now() - judgeStart) / 1000).toFixed(1);
    return { completed: false, reason: `判断调用失败: ${err.message}`, judgeDuration: `${judgeDuration}s` };
  }
}

// ─── ANSI Colors ─────────────────────────────────────────

const color = {
  green: (s) => `\x1b[32m${s}\x1b[0m`,
  red: (s) => `\x1b[31m${s}\x1b[0m`,
  yellow: (s) => `\x1b[33m${s}\x1b[0m`,
  gray: (s) => `\x1b[90m${s}\x1b[0m`,
  bold: (s) => `\x1b[1m${s}\x1b[0m`,
  cyan: (s) => `\x1b[36m${s}\x1b[0m`,
};

// ─── State ───────────────────────────────────────────────

let currentProcess = null;
let currentTaskIndex = -1;
let currentTaskStartTime = 0;
let shouldStop = false;
let allTasks = [];
let results = [];
let logPath = '';
let queueStartTime = 0;
let logFd = null;

// ─── JSON Loading & Validation ───────────────────────────

const REQUIRED_FIELDS = ['id', 'name', 'prompt', 'model'];

function loadTasks(filePath) {
  const absPath = path.resolve(filePath);

  if (!fs.existsSync(absPath)) {
    throw new Error(`文件不存在: ${absPath}`);
  }

  const raw = fs.readFileSync(absPath, 'utf-8');

  let parsed;
  try {
    parsed = JSON.parse(raw);
  } catch {
    throw new Error(`JSON 解析失败: ${absPath} 不是合法的 JSON 文件`);
  }

  if (!Array.isArray(parsed.tasks) || parsed.tasks.length === 0) {
    throw new Error('任务列表为空或 tasks 字段缺失');
  }

  const ids = new Set();
  for (let i = 0; i < parsed.tasks.length; i++) {
    const task = parsed.tasks[i];
    for (const field of REQUIRED_FIELDS) {
      if (!task[field]) {
        throw new Error(`任务 #${i + 1} 缺少必填字段: ${field}`);
      }
    }
    if (ids.has(task.id)) {
      throw new Error(`任务 ID 重复: ${task.id}`);
    }
    ids.add(task.id);
  }

  return parsed.tasks;
}

// ─── Cross-Platform Claude Command ──────────────────────

function getClaudeCommand() {
  return process.platform === 'win32' ? 'claude.cmd' : 'claude';
}

// ─── Windows Git Bash Auto-Detection ────────────────────

function findGitBash() {
  if (process.env.CLAUDE_CODE_GIT_BASH_PATH) {
    return process.env.CLAUDE_CODE_GIT_BASH_PATH;
  }

  if (process.platform !== 'win32') return null;

  const candidates = [
    path.join(process.env.ProgramFiles || 'C:\\Program Files', 'Git', 'bin', 'bash.exe'),
    path.join(process.env['ProgramFiles(x86)'] || 'C:\\Program Files (x86)', 'Git', 'bin', 'bash.exe'),
    path.join(process.env.ProgramFiles || 'C:\\Program Files', 'Git', 'usr', 'bin', 'bash.exe'),
    path.join(process.env['ProgramFiles(x86)'] || 'C:\\Program Files (x86)', 'Git', 'usr', 'bin', 'bash.exe'),
  ];

  try {
    const gitPath = execSync('where git', { stdio: 'pipe', encoding: 'utf-8', shell: true }).trim().split('\n')[0].trim();
    if (gitPath) {
      const gitDir = path.resolve(path.dirname(gitPath), '..');
      candidates.unshift(
        path.join(gitDir, 'bin', 'bash.exe'),
        path.join(gitDir, 'usr', 'bin', 'bash.exe'),
      );
    }
  } catch {
    // git not in PATH
  }

  for (const candidate of candidates) {
    if (fs.existsSync(candidate)) {
      return candidate;
    }
  }

  return null;
}

let resolvedGitBashPath = null;

// ─── Logging ─────────────────────────────────────────────

function initLog() {
  const logsDir = path.join(SKILL_HOME, 'logs');
  fs.mkdirSync(logsDir, { recursive: true });

  const now = new Date();
  const ts = now.getFullYear().toString()
    + String(now.getMonth() + 1).padStart(2, '0')
    + String(now.getDate()).padStart(2, '0')
    + '-'
    + String(now.getHours()).padStart(2, '0')
    + String(now.getMinutes()).padStart(2, '0')
    + String(now.getSeconds()).padStart(2, '0');

  logPath = path.join(logsDir, `run-${ts}.log`);
  logFd = fs.openSync(logPath, 'a');
}

function logWrite(text) {
  if (logFd !== null) {
    fs.writeSync(logFd, text);
  }
}

function logClose() {
  if (logFd !== null) {
    fs.closeSync(logFd);
    logFd = null;
  }
}

function log(taskId, event, detail) {
  const ts = new Date().toISOString();
  const line = `[${ts}] [${taskId}] ${event.padEnd(9)} | ${detail}`;
  logWrite(line + '\n');

  switch (event.trim()) {
    case 'STARTED':
      console.log(color.yellow(`[${taskId}] ▶ ${detail}`));
      break;
    case 'COMPLETED':
      console.log(color.green(`[${taskId}] ✓ ${detail}`));
      break;
    case 'FAILED':
      console.log(color.red(`[${taskId}] ✗ ${detail}`));
      break;
    case 'COMMAND':
      console.log(color.cyan(`[${taskId}] $ ${detail}`));
      break;
    case 'JUDGE':
      console.log(color.bold(`[${taskId}] 🔍 ${detail}`));
      break;
    case 'STDOUT':
    case 'STDERR':
      process.stdout.write(color.gray(`  ${detail}\n`));
      break;
    default:
      console.log(`[${taskId}] ${detail}`);
  }
}

// ─── Task Execution ──────────────────────────────────────

function executeTask(task, index) {
  return new Promise((resolve) => {
    currentTaskIndex = index;
    currentTaskStartTime = Date.now();

    const cmd = getClaudeCommand();
    const args = ['-p', task.prompt, '--model', task.model, '--dangerously-skip-permissions'];
    const cwd = task.workdir ? path.resolve(task.workdir) : process.cwd();
    const childEnv = resolvedGitBashPath
      ? { ...process.env, CLAUDE_CODE_GIT_BASH_PATH: resolvedGitBashPath }
      : process.env;

    // Build full command string for logging
    const fullCmd = `${cmd} ${args.map(a => /[ "'\\]/.test(a) ? `"${a.replace(/"/g, '\\"')}"` : a).join(' ')}`;

    log(task.id, 'STARTED', `${task.name} | model: ${task.model} | workdir: ${cwd}`);
    log(task.id, 'COMMAND', fullCmd);

    let output = '';
    let resolved = false;
    const child = spawn(cmd, args, {
      cwd,
      stdio: ['ignore', 'pipe', 'pipe'],
      shell: process.platform === 'win32',
      env: childEnv,
    });

    currentProcess = child;

    // Three-signal gate: wait for stdout end + stderr end + process exit
    // On Windows with shell:true, cmd.exe can fire exit before streams finish
    let stdoutDone = false;
    let stderrDone = false;
    let processExitCode = null;
    let processExited = false;

    function tryFinalize() {
      if (!stdoutDone || !stderrDone || !processExited || resolved) return;
      resolved = true;

      currentProcess = null;
      const duration = (Date.now() - currentTaskStartTime) / 1000;
      const exitCode = processExitCode ?? 1;

      // Direct AI judging
      const judgeResult = judgeByAI(task.id, output, log);
      const status = judgeResult.completed ? 'completed' : 'failed';

      log(task.id, 'JUDGE', `判断结果: ${status} | 判断耗时: ${judgeResult.judgeDuration} | reason: ${judgeResult.reason}`);

      if (status === 'completed') {
        log(task.id, 'COMPLETED', `耗时: ${duration.toFixed(1)}s | exit code: ${exitCode} | judge: ${judgeResult.reason}`);
      } else {
        log(task.id, 'FAILED', `耗时: ${duration.toFixed(1)}s | exit code: ${exitCode} | judge: failed (${judgeResult.reason})`);
      }

      resolve({ id: task.id, name: task.name, status, exitCode, duration, output, judgeResult });
    }

    child.stdout?.on('data', (data) => {
      const text = data.toString();
      output += text;
      log(task.id, 'STDOUT', text.trimEnd());
    });
    child.stdout?.on('end', () => {
      stdoutDone = true;
      tryFinalize();
    });

    child.stderr?.on('data', (data) => {
      const text = data.toString();
      output += text;
      log(task.id, 'STDERR', text.trimEnd());
    });
    child.stderr?.on('end', () => {
      stderrDone = true;
      tryFinalize();
    });

    if (!child.stdout) stdoutDone = true;
    if (!child.stderr) stderrDone = true;

    child.on('exit', (code) => {
      processExitCode = code;
      processExited = true;
      tryFinalize();
    });

    child.on('error', (err) => {
      if (resolved) return;
      resolved = true;
      currentProcess = null;
      const duration = (Date.now() - currentTaskStartTime) / 1000;
      log(task.id, 'FAILED', `进程启动失败: ${err.message}`);
      resolve({ id: task.id, name: task.name, status: 'failed', exitCode: -1, duration, output: err.message });
    });
  });
}

// ─── Queue Runner ────────────────────────────────────────

function clearContext(task) {
  const cwd = task.workdir ? path.resolve(task.workdir) : process.cwd();
  const childEnv = resolvedGitBashPath
    ? { ...process.env, CLAUDE_CODE_GIT_BASH_PATH: resolvedGitBashPath }
    : process.env;

  log(task.id, 'CLEAR', '清理上下文...');
  try {
    execSync(`${getClaudeCommand()} -p "/clear" --dangerously-skip-permissions`, {
      cwd,
      env: childEnv,
      stdio: 'pipe',
      timeout: 60000,
      shell: process.platform === 'win32',
    });
  } catch (e) {
    log(task.id, 'CLEAR', `清理失败(忽略): ${e.message}`);
  }
}

async function runQueue(tasks) {
  allTasks = tasks;
  results = [];
  queueStartTime = Date.now();

  for (let i = 0; i < tasks.length; i++) {
    if (shouldStop) {
      for (let j = i; j < tasks.length; j++) {
        results.push({
          id: tasks[j].id,
          name: tasks[j].name,
          status: 'cancelled',
          exitCode: null,
          duration: 0,
          output: '',
        });
      }
      break;
    }

    // JUDGE 完成后才执行 CLEAR
    if (i > 0) {
      clearContext(tasks[i]);
    }

    const result = await executeTask(tasks[i], i);
    results.push(result);

    if (result.status === 'failed') {
      for (let j = i + 1; j < tasks.length; j++) {
        results.push({
          id: tasks[j].id,
          name: tasks[j].name,
          status: 'pending',
          exitCode: null,
          duration: 0,
          output: '',
        });
      }
      break;
    }
  }

  return results;
}

// ─── Execution Report ────────────────────────────────────

function printReport(results, logFilePath) {
  const totalDuration = (Date.now() - queueStartTime) / 1000;
  const completed = results.filter(r => r.status === 'completed').length;
  const failed = results.filter(r => r.status === 'failed').length;
  const cancelled = results.filter(r => r.status === 'cancelled').length;
  const pending = results.filter(r => r.status === 'pending').length;

  const lines = [];
  lines.push('');
  lines.push('═══════════════════════════════');
  lines.push('         执行报告');
  lines.push('═══════════════════════════════');
  lines.push(`总任务数: ${results.length}`);
  lines.push(`已完成:   ${completed} ✓`);
  lines.push(`失败:     ${failed} ✗`);
  lines.push(`已取消:   ${cancelled} ○`);
  lines.push(`未执行:   ${pending} ○`);
  lines.push('');
  lines.push('任务明细:');

  for (let i = 0; i < results.length; i++) {
    const r = results[i];
    const num = `#${i + 1}`;

    let statusChar;
    let detail;

    switch (r.status) {
      case 'completed':
        statusChar = '✓';
        detail = `${r.duration.toFixed(1)}s`;
        break;
      case 'failed':
        statusChar = '✗';
        detail = `${r.duration.toFixed(1)}s (exit code: ${r.exitCode})`;
        break;
      case 'cancelled':
        statusChar = '○';
        detail = '(已取消)';
        break;
      default:
        statusChar = '○';
        detail = '(未执行)';
    }

    lines.push(`  ${num} ${r.id} ${r.name.padEnd(16)} ${statusChar}  ${detail}`);
  }

  lines.push('');
  lines.push(`总耗时: ${totalDuration.toFixed(1)}s`);
  lines.push(`日志文件: ${logFilePath}`);
  lines.push('═══════════════════════════════');

  const report = lines.join('\n');
  console.log(color.bold(report));
  logWrite('\n' + report + '\n');
}

// ─── Status Display ──────────────────────────────────────

function showStatus() {
  if (currentTaskIndex < 0) return;

  const elapsed = ((Date.now() - currentTaskStartTime) / 1000).toFixed(0);
  const task = allTasks[currentTaskIndex];
  const completedCount = results.filter(r => r.status === 'completed').length;

  console.log('');
  console.log(color.cyan('══ 当前状态 ══'));
  console.log(color.yellow(`正在执行: #${currentTaskIndex + 1} ${task.id} ${task.name} (已运行 ${elapsed}s)`));
  console.log(`已完成: ${completedCount}/${allTasks.length}`);
  console.log(`剩余: ${allTasks.length - currentTaskIndex - 1}`);

  const remaining = allTasks.slice(currentTaskIndex + 1);
  if (remaining.length > 0) {
    console.log('');
    console.log('待执行队列:');
    remaining.forEach((t, i) => {
      console.log(`  #${currentTaskIndex + 2 + i} ${t.id} ${t.name}`);
    });
  }
  console.log('');
}

// ─── Input Handling ──────────────────────────────────────

function setupStdinListener() {
  if (!process.stdin.isTTY) return;

  process.stdin.setRawMode(true);
  process.stdin.resume();
  process.stdin.setEncoding('utf-8');

  process.stdin.on('data', (key) => {
    if (key === 's') {
      showStatus();
    } else if (key === 'q') {
      console.log(color.yellow('\n⏹ 收到优雅终止请求，等待当前任务完成...'));
      shouldStop = true;
    } else if (key === '\u0003') {
      handleForceStop();
    }
  });
}

function cleanupStdin() {
  if (process.stdin.isTTY) {
    process.stdin.setRawMode(false);
    process.stdin.pause();
  }
}

// ─── Signal Handling ─────────────────────────────────────

function handleForceStop() {
  console.log(color.red('\n⛔ 强制终止...'));

  if (currentProcess) {
    currentProcess.kill();
    currentProcess = null;
  }

  if (currentTaskIndex >= 0 && results.length <= currentTaskIndex) {
    const task = allTasks[currentTaskIndex];
    const duration = (Date.now() - currentTaskStartTime) / 1000;
    results.push({
      id: task.id,
      name: task.name,
      status: 'failed',
      exitCode: -1,
      duration,
      output: '(强制终止)',
    });
  }

  for (let i = results.length; i < allTasks.length; i++) {
    results.push({
      id: allTasks[i].id,
      name: allTasks[i].name,
      status: 'cancelled',
      exitCode: null,
      duration: 0,
      output: '',
    });
  }

  printReport(results, logPath);
  cleanupStdin();
  logClose();
  process.exit(1);
}

function setupSignalHandlers() {
  process.on('SIGINT', handleForceStop);
  process.on('SIGTERM', handleForceStop);
}

// ─── Main ────────────────────────────────────────────────

async function main() {
  const filePath = process.argv[2];

  if (!filePath) {
    console.error('用法: node queue-runner.mjs <tasks.json>');
    process.exit(1);
  }

  let tasks;
  try {
    tasks = loadTasks(filePath);
  } catch (err) {
    console.error(`错误: ${err.message}`);
    process.exit(1);
  }

  // Auto-detect Git Bash on Windows
  if (process.platform === 'win32') {
    resolvedGitBashPath = findGitBash();
    if (resolvedGitBashPath) {
      console.log(color.green(`✓ Git Bash: ${resolvedGitBashPath}`));
    } else {
      console.log(color.red('⚠ 未找到 Git Bash — Claude CLI 在 Windows 上需要 Git Bash'));
      console.log(color.yellow('  请安装 Git for Windows 或设置环境变量 CLAUDE_CODE_GIT_BASH_PATH'));
    }
    console.log('');
  }

  console.log(color.bold(`\n📋 已加载 ${tasks.length} 个任务:\n`));
  for (let i = 0; i < tasks.length; i++) {
    console.log(`  #${i + 1} ${tasks[i].id} - ${tasks[i].name} (${tasks[i].model})`);
  }
  console.log('');

  if (process.stdin.isTTY) {
    console.log(color.gray('提示: 按 s 查看状态 | 按 q 优雅终止 | Ctrl+C 强制终止\n'));
  }

  initLog();
  setupSignalHandlers();
  setupStdinListener();

  try {
    const finalResults = await runQueue(tasks);
    printReport(finalResults, logPath);
  } finally {
    cleanupStdin();
    logClose();
  }
}

main().catch((err) => {
  console.error(`致命错误: ${err.message}`);
  cleanupStdin();
  logClose();
  process.exit(1);
});
