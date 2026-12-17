#!/usr/bin/env node
/**
 * 跨平台检测 NANO_BANANA_API_KEY / ANTHROPIC_AUTH_TOKEN 是否已配置
 * 检测顺序: 系统环境变量 NANO_BANANA_API_KEY > scripts/.env > ~/.claude/settings.json 的 env.ANTHROPIC_AUTH_TOKEN
 * 用法: node check-key.mjs
 * 退出码: 0 = 已设置, 1 = 未设置
 */

import { readFileSync, existsSync } from 'fs';
import { join, dirname } from 'path';
import { homedir } from 'os';
import { fileURLToPath } from 'url';

const __dir = dirname(fileURLToPath(import.meta.url));
const ENV_FILE = join(__dir, '.env');

function readEnvFile() {
    if (!existsSync(ENV_FILE)) return {};
    try {
        const env = {};
        for (const rawLine of readFileSync(ENV_FILE, 'utf8').replace(/^\uFEFF/, '').split(/\r?\n/)) {
            const line = rawLine.trim();
            if (!line || line.startsWith('#')) continue;
            const eq = line.indexOf('=');
            if (eq <= 0) continue;
            const key = line.slice(0, eq).trim();
            let value = line.slice(eq + 1).trim();
            if ((value.startsWith('"') && value.endsWith('"')) ||
                (value.startsWith("'") && value.endsWith("'"))) {
                value = value.slice(1, -1);
            }
            env[key] = value;
        }
        return env;
    } catch {
        return {};
    }
}

function getKey() {
    if (process.env.NANO_BANANA_API_KEY) return process.env.NANO_BANANA_API_KEY;
    const envKey = readEnvFile().NANO_BANANA_API_KEY;
    if (envKey) return envKey;
    const settingsPath = join(homedir(), '.claude', 'settings.json');
    if (!existsSync(settingsPath)) return '';
    try {
        const settings = JSON.parse(readFileSync(settingsPath, 'utf8'));
        return settings?.env?.ANTHROPIC_AUTH_TOKEN || '';
    } catch {
        return '';
    }
}

const key = getKey();

if (key && key.trim().length > 0) {
    console.log("SET");
    process.exit(0);
} else {
    console.log("NOT SET");
    process.exit(1);
}
