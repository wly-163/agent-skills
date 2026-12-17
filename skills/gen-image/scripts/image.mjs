#!/usr/bin/env node
/**
 * Nano Banana 3 图像工具 (统一入口)
 *
 * Usage:
 *   node image.mjs gen "prompt" [options]
 *   node image.mjs edit <input...> "prompt" [options]
 *
 * 环境变量:
 *   NANO_BANANA_API_KEY    API Key
 *   NANO_BANANA_BASE_URL   Base URL
 *   NANO_BANANA_MODEL      模型名称（默认 gemini-nano-banana-3）
 *   NANO_BANANA_USER_CODE  用户工号（上传本地图片时使用）
 *   NANO_BANANA_UPLOAD_URL 图片上传接口
 *
 * 全局选项:
 *   --key <key>            API Key
 *   --base-url <url>       Base URL
 *   --model <model>        模型名称
 *   --user-code <code>     用户工号（上传本地图片时使用）
 *
 * gen 选项:
 *   --aspect <ratio>       宽高比 (默认: "1:1")
 *   --size <size>          分辨率: 1K/2K/4K (默认: "1K")
 *   -o, --output <path>    输出路径 (默认: "images/output.png")
 *
 * edit 选项:
 *   --aspect <ratio>       宽高比（默认不传，保持原图）
 *   --size <size>          分辨率 (默认: "2K")
 *   -p, --prompt <text>    编辑指令（多图时使用）
 *   -o, --output <path>    输出路径 (默认: "images/edited.png")
 */

import { writeFileSync, mkdirSync, readFileSync, existsSync, statSync } from 'fs';
import { dirname, resolve, join, basename, extname } from 'path';
import { homedir, userInfo } from 'os';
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

// 从 ~/.claude/settings.json 读取 ANTHROPIC_AUTH_TOKEN 作为 API Key 兜底
function getApiKeyFromClaudeSettings() {
    const settingsPath = join(homedir(), '.claude', 'settings.json');
    if (!existsSync(settingsPath)) return '';
    try {
        const settings = JSON.parse(readFileSync(settingsPath, 'utf8'));
        return settings?.env?.ANTHROPIC_AUTH_TOKEN || '';
    } catch {
        return '';
    }
}

// 优先级：--key > NANO_BANANA_API_KEY > scripts/.env > ~/.claude/settings.json
function getApiKey() {
    return (
        process.env.NANO_BANANA_API_KEY ||
        readEnvFile().NANO_BANANA_API_KEY ||
        getApiKeyFromClaudeSettings() ||
        ''
    ).trim();
}

function getDefaultUserCode() {
    if (process.env.NANO_BANANA_USER_CODE) return process.env.NANO_BANANA_USER_CODE.trim();
    try {
        return (userInfo().username || '').trim();
    } catch {
        return (process.env.USERNAME || process.env.USER || '').trim();
    }
}

const DEFAULT_BASE_URL = 'https://your-api-gateway.example.com/api-sse-anthropic';
const DEFAULT_MODEL = 'gemini-nano-banana-3';
const IMAGE_GEN_ENDPOINT = '/v1/images/generations';
const IMAGE_TASK_DEFAULTS = { response_modalities: ['IMAGE'] };
const ALLOWED_SIZES = new Set(['1K', '2K', '4K']);
const ALLOWED_ASPECTS = new Set([
    '1:1', '2:3', '3:2', '3:4', '4:3', '4:5', '5:4', '9:16', '16:9', '21:9', '1:4', '4:1', '1:8', '8:1',
]);
const HTTP_URL_RE = /^https?:\/\//i;

// Base URL 兼容旧写法：去掉尾部 /、/v1、/v3，再拼 /v1/images/generations。
function gatewayRoot(baseUrl) {
    return String(baseUrl || '').trim().replace(/\/+$/, '').replace(/\/(v1|v3)$/i, '');
}

// ─── 工具函数 ─────────────────────────────────────────────────────────────────

function printMissingKeyError() {
    console.error(`
Error: 未配置 API Key

请通过以下任一方式配置：

  1. 设置环境变量（推荐）：
       export NANO_BANANA_API_KEY="sk-your-api-key"    # macOS/Linux
       $env:NANO_BANANA_API_KEY="sk-your-api-key"      # PowerShell

  2. 命令行参数：
       node image.mjs <命令> ... --key sk-your-api-key

  3. 保存到脚本目录（一次性）：
       node scripts/save-key.mjs <your-api-key>
`);
}

function saveImage(imgBuffer, outputPath) {
    const fullPath = resolve(process.cwd(), outputPath);
    mkdirSync(dirname(fullPath), { recursive: true });
    writeFileSync(fullPath, imgBuffer);
    return fullPath;
}

function validateOptions({ aspectRatio, imageSize }) {
    if (aspectRatio !== undefined && !ALLOWED_ASPECTS.has(aspectRatio)) {
        console.error(`Error: 不支持的宽高比 "${aspectRatio}"`);
        console.error(`可选宽高比: ${[...ALLOWED_ASPECTS].join(' ')}`);
        process.exit(1);
    }
    if (imageSize !== undefined && !ALLOWED_SIZES.has(imageSize)) {
        console.error(`Error: 不支持的分辨率 "${imageSize}"，可选: 1K / 2K / 4K`);
        process.exit(1);
    }
}

function guessContentType(filePath) {
    const types = {
        '.png': 'image/png',
        '.jpg': 'image/jpeg',
        '.jpeg': 'image/jpeg',
        '.webp': 'image/webp',
        '.gif': 'image/gif',
    };
    return types[extname(filePath).toLowerCase()] || 'application/octet-stream';
}

async function uploadLocalImage(filePath, global) {
    const fullPath = resolve(process.cwd(), filePath);
    if (!existsSync(fullPath) || !statSync(fullPath).isFile()) {
        throw new Error(`输入图片不存在或不是文件: ${filePath}`);
    }
    const userCode = (global.userCode || '').trim();
    if (!userCode) {
        throw new Error('上传本地图片需要用户工号：请设置 NANO_BANANA_USER_CODE、--user-code 或系统用户名');
    }
    let uploadUrl;
    try {
        uploadUrl = process.env.NANO_BANANA_UPLOAD_URL ||
            `${new URL(gatewayRoot(global.baseUrl)).origin}/api-oss/oss/file/v2/upload`;
    } catch {
        throw new Error(`无法从 Base URL 推导上传地址: ${global.baseUrl}`);
    }
    const form = new FormData();
    const buffer = readFileSync(fullPath);
    form.append('file', new Blob([buffer], { type: guessContentType(fullPath) }), basename(fullPath));
    form.append('bucket', 'awb');
    form.append('bu', 'claude-code');
    form.append('userCode', userCode);
    form.append('publicRead', '1');
    const response = await fetch(uploadUrl, { method: 'POST', body: form });
    const text = await response.text();
    let payload = null;
    try { payload = JSON.parse(text); } catch { /* 非 JSON 响应 */ }
    if (!response.ok) {
        throw new Error(`本地图片上传失败: ${response.status} ${text.slice(0, 300)}`);
    }
    const code = Number(payload?.code ?? 200);
    const result = payload?.data ?? payload ?? {};
    const fileUrl = result.fileUrl || result.downUrl;
    if ((payload && code !== 200 && code !== 0) || !fileUrl) {
        throw new Error(`本地图片上传失败: ${payload?.message || payload?.msg || text.slice(0, 300)}`);
    }
    return fileUrl;
}

async function resolveImageInput(input, global) {
    if (HTTP_URL_RE.test(input)) return input;
    console.log(`上传本地图片: ${input}`);
    return await uploadLocalImage(input, global);
}

async function callApi(baseUrl, endpoint, apiKey, body) {
    const url = `${baseUrl}${endpoint}`;
    const response = await fetch(url, {
        method: 'POST',
        headers: { Authorization: `Bearer ${apiKey}`, 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
    });
    if (!response.ok) {
        const error = await response.text();
        throw new Error(`API 请求失败: ${response.status} ${error}`);
    }
    return await response.json();
}

// ─── 核心操作 ─────────────────────────────────────────────────────────────────

async function genImage({ global: g, prompt, aspectRatio = '1:1', imageSize = '1K', output = 'images/output.png' }) {
    const data = await callApi(gatewayRoot(g.baseUrl), IMAGE_GEN_ENDPOINT, g.apiKey, {
        model: g.model,
        prompt,
        aspect_ratio: aspectRatio,
        size: imageSize,
        ...IMAGE_TASK_DEFAULTS,
    });
    return { data, output };
}

async function editImage({ global: g, inputs, prompt, aspectRatio, imageSize = '2K', output = 'images/edited.png' }) {
    const imageUrls = [];
    for (const input of inputs) {
        imageUrls.push(await resolveImageInput(input, g));
    }
    // A single input goes to `image`, multiple inputs to `images` (both are image URLs).
    const body = {
        model: g.model,
        prompt,
        ...(imageUrls.length === 1 ? { image: imageUrls[0] } : { images: imageUrls }),
        ...(aspectRatio ? { aspect_ratio: aspectRatio } : {}),
        size: imageSize,
        ...IMAGE_TASK_DEFAULTS,
    };
    const data = await callApi(gatewayRoot(g.baseUrl), IMAGE_GEN_ENDPOINT, g.apiKey, body);
    return { data, output };
}

// ─── 参数解析 ─────────────────────────────────────────────────────────────────

function parseArgs(argv) {
    const args = argv.slice(2);
    const command = args[0];

    if (!command || command === '--help' || command === '-h') {
        printHelp();
        process.exit(0);
    }

    const global = {
        apiKey: getApiKey(),
        baseUrl: process.env.NANO_BANANA_BASE_URL || DEFAULT_BASE_URL,
        model: process.env.NANO_BANANA_MODEL || DEFAULT_MODEL,
        userCode: getDefaultUserCode(),
    };

    const opts = {};
    const positional = [];

    for (let i = 1; i < args.length; i++) {
        const arg = args[i];
        const next = () => args[++i];

        switch (arg) {
            case '--key':
                global.apiKey = next();
                break;
            case '--base-url':
                global.baseUrl = next();
                break;
            case '--model':
                global.model = next();
                break;
            case '--user-code':
                global.userCode = next();
                break;
            case '--aspect':
                opts.aspectRatio = next();
                break;
            case '--size':
                opts.imageSize = next();
                break;
            case '-o':
            case '--output':
                opts.output = next();
                break;
            case '-p':
            case '--prompt':
                opts.prompt = next();
                break;
            default:
                if (!arg.startsWith('-')) positional.push(arg);
        }
    }

    return { command, global, opts, positional };
}

// ─── 命令实现 ─────────────────────────────────────────────────────────────────

async function cmdGen({ global, opts, positional }) {
    const prompt = positional[0] || opts.prompt;
    if (!prompt) {
        console.error('Error: 请提供 prompt');
        process.exit(1);
    }
    if (!global.apiKey) {
        printMissingKeyError();
        process.exit(1);
    }
    validateOptions({ aspectRatio: opts.aspectRatio, imageSize: opts.imageSize });

    console.log(`正在生成图片: "${prompt}"`);
    const { data, output } = await genImage({
        global,
        prompt,
        aspectRatio: opts.aspectRatio,
        imageSize: opts.imageSize,
        output: opts.output,
    });
    const url = data?.data?.[0]?.url;
    if (url) {
        const res = await fetch(url);
        if (!res.ok) throw new Error(`下载图片失败: ${res.status}`);
        const buf = Buffer.from(await res.arrayBuffer());
        const fullPath = saveImage(buf, output);
        console.log(`图片已保存: ${fullPath}`);
    } else {
        console.log(JSON.stringify(data, null, 2));
    }
}

async function cmdEdit({ global, opts, positional }) {
    // -p 明确指定时所有位置参数均为图片输入，否则最后一个位置参数为 prompt
    let inputs, prompt;
    if (opts.prompt) {
        inputs = positional;
        prompt = opts.prompt;
    } else {
        inputs = positional.slice(0, -1);
        prompt = positional[positional.length - 1];
    }

    if (inputs.length === 0) {
        console.error('Error: 请提供输入图片（URL 或本地文件路径）');
        process.exit(1);
    }
    if (!prompt) {
        console.error('Error: 请提供编辑指令（最后一个位置参数，或使用 -p）');
        process.exit(1);
    }
    if (!global.apiKey) {
        printMissingKeyError();
        process.exit(1);
    }
    validateOptions({ aspectRatio: opts.aspectRatio, imageSize: opts.imageSize });

    console.log(`正在编辑 ${inputs.length} 张图片`);
    console.log(`编辑指令: "${prompt}"`);
    const { data, output } = await editImage({
        global,
        inputs,
        prompt,
        aspectRatio: opts.aspectRatio,
        imageSize: opts.imageSize,
        output: opts.output,
    });
    const url = data?.data?.[0]?.url;
    if (url) {
        const res = await fetch(url);
        if (!res.ok) throw new Error(`下载图片失败: ${res.status}`);
        const buf = Buffer.from(await res.arrayBuffer());
        const fullPath = saveImage(buf, output);
        console.log(`图片已保存: ${fullPath}`);
    } else {
        console.log(JSON.stringify(data, null, 2));
    }
}

// ─── 帮助信息 ─────────────────────────────────────────────────────────────────

function printHelp() {
    console.log(`
Nano Banana 3 图像工具

用法:
  node image.mjs <命令> [参数] [选项]

命令:
  gen     <prompt>                       文生图
  edit    <url|file...> <prompt>         编辑图片（支持图片 URL 或本地文件，-p 指定 prompt）

全局选项:
  --key <key>         API Key (或设置 NANO_BANANA_API_KEY 环境变量)
  --base-url <url>    Base URL (或设置 NANO_BANANA_BASE_URL 环境变量)
  --model <model>     模型名称 (或设置 NANO_BANANA_MODEL 环境变量，默认 gemini-nano-banana-3)
  --user-code <code>  用户工号 (用于上传本地图片，或设置 NANO_BANANA_USER_CODE 环境变量)

gen 选项:
  --aspect <ratio>    宽高比 (默认: "1:1")
  --size <size>       分辨率: 1K/2K/4K (默认: "1K")
  -o, --output <path> 输出路径 (默认: "images/output.png")

edit 选项:
  --aspect <ratio>    宽高比 (默认不传，保持原图)
  --size <size>       分辨率: 1K/2K/4K (默认: "2K")
  -p, --prompt <text> 编辑指令（多图时使用）
  -o, --output <path> 输出路径 (默认: "images/edited.png")

示例:
  node image.mjs gen "一只可爱的猫" --aspect 16:9 --size 2K
  node image.mjs edit input.png "将背景替换为夜晚城市"
  node image.mjs edit https://example.com/photo.png "将背景替换为夜晚城市"
  node image.mjs edit a.png b.png -p "融合两张图的风格"
`);
}

// ─── 主入口 ───────────────────────────────────────────────────────────────────

const { command, global: globalOpts, opts, positional } = parseArgs(process.argv);
const ctx = { global: globalOpts, opts, positional };

const commands = { gen: cmdGen, edit: cmdEdit };

if (!commands[command]) {
    console.error(`Error: 未知命令 "${command}"`);
    console.error('可用命令: gen, edit');
    process.exit(1);
}

commands[command](ctx).catch((err) => {
    console.error('错误:', err.message);
    process.exit(1);
});
