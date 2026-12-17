#!/usr/bin/env node
/**
 * 保存 API Key 到本地文件 scripts/.env
 * 用法: node save-key.mjs <api-key>
 *       node save-key.mjs --show    # 检查是否已保存（不显示实际值）
 *       node save-key.mjs --clear   # 清除已保存的 key
 */

import { writeFileSync, readFileSync, existsSync, unlinkSync } from 'fs';
import { fileURLToPath } from 'url';
import { dirname, join } from 'path';

const __dir = dirname(fileURLToPath(import.meta.url));
const ENV_FILE = join(__dir, '.env');

function loadEnv() {
    if (!existsSync(ENV_FILE)) return {};
    return Object.fromEntries(
        readFileSync(ENV_FILE, 'utf8')
            .split('\n')
            .filter((l) => l.includes('='))
            .map((l) => l.split('=').map((s) => s.trim()))
            .map(([k, ...v]) => [k, v.join('=')])
    );
}

function saveEnv(data) {
    const content = Object.entries(data)
        .map(([k, v]) => `${k}=${v}`)
        .join('\n') + '\n';
    writeFileSync(ENV_FILE, content, 'utf8');
}

const arg = process.argv[2];

if (!arg || arg === '--help' || arg === '-h') {
    console.log(`用法:
  node save-key.mjs <api-key>   保存 API Key
  node save-key.mjs --show      检查是否已保存
  node save-key.mjs --clear     清除已保存的 key`);
    process.exit(0);
}

if (arg === '--show') {
    const env = loadEnv();
    if (env.NANO_BANANA_API_KEY) {
        const key = env.NANO_BANANA_API_KEY;
        const masked = key.slice(0, 6) + '*'.repeat(Math.max(0, key.length - 10)) + key.slice(-4);
        console.log(`已保存: ${masked}`);
    } else {
        console.log('未保存');
    }
    process.exit(0);
}

if (arg === '--clear') {
    const env = loadEnv();
    delete env.NANO_BANANA_API_KEY;
    if (Object.keys(env).length === 0) {
        if (existsSync(ENV_FILE)) unlinkSync(ENV_FILE);
    } else {
        saveEnv(env);
    }
    console.log('已清除');
    process.exit(0);
}

// 保存 key
const key = arg.trim();
if (!key) {
    console.error('Error: API Key 不能为空');
    process.exit(1);
}

const env = loadEnv();
env.NANO_BANANA_API_KEY = key;
saveEnv(env);

const masked = key.slice(0, 6) + '*'.repeat(Math.max(0, key.length - 10)) + key.slice(-4);
console.log(`API Key 已保存: ${masked}`);
console.log(`保存位置: ${ENV_FILE}`);
