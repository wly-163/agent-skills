/**
 * 从 scripts/.env 加载环境变量（不覆盖已有环境变量）
 * 优先级: 命令行参数 > 系统环境变量 > scripts/.env 文件
 */

import { readFileSync, existsSync } from 'fs';
import { fileURLToPath } from 'url';
import { dirname, join } from 'path';

const __dir = dirname(fileURLToPath(import.meta.url));
const ENV_FILE = join(__dir, '.env');

export function loadLocalEnv() {
    if (!existsSync(ENV_FILE)) return;
    const lines = readFileSync(ENV_FILE, 'utf8').split('\n');
    for (const line of lines) {
        const trimmed = line.trim();
        if (!trimmed || trimmed.startsWith('#')) continue;
        const idx = trimmed.indexOf('=');
        if (idx === -1) continue;
        const key = trimmed.slice(0, idx).trim();
        const value = trimmed.slice(idx + 1).trim();
        // 不覆盖已有的系统环境变量
        if (key && !(key in process.env)) {
            process.env[key] = value;
        }
    }
}
