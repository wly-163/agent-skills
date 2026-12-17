#!/usr/bin/env node
// Cross-platform cookie injection script for agent-browser
// Usage: node inject-cookies.js <cookies-json-file>
// Reads cookies from JSON, generates and executes agent-browser cookies set commands

const fs = require('fs');
const path = require('path');
const os = require('os');
const { execSync } = require('child_process');

const cookieFile = process.argv[2];
if (!cookieFile) {
  console.error('Usage: node inject-cookies.js <cookies-json-file>');
  process.exit(1);
}

const raw = JSON.parse(fs.readFileSync(cookieFile, 'utf8'));

// Robust extraction: handle different JSON structures from agent-browser cookies get --json
let cookies;
if (raw.data && Array.isArray(raw.data.cookies)) {
  cookies = raw.data.cookies;
} else if (Array.isArray(raw.cookies)) {
  cookies = raw.cookies;
} else if (Array.isArray(raw.data)) {
  cookies = raw.data;
} else if (Array.isArray(raw)) {
  cookies = raw;
} else {
  console.error('Cannot find cookies array in JSON. Structure:', JSON.stringify(Object.keys(raw)));
  process.exit(1);
}

console.log(`Found ${cookies.length} cookies to inject`);

for (const c of cookies) {
  const host = c.domain.replace(/^\./, '');
  const url = 'https://' + host + (c.path || '/');
  const args = [
    'agent-browser', 'cookies', 'set',
    JSON.stringify(c.name), JSON.stringify(c.value),
    '--url', JSON.stringify(url),
    '--domain', JSON.stringify(c.domain),
    '--path', JSON.stringify(c.path || '/')
  ];
  if (c.httpOnly) args.push('--httpOnly');
  if (c.secure) args.push('--secure');

  const cmd = args.join(' ');
  try {
    execSync(cmd, { stdio: 'inherit', shell: true });
  } catch (e) {
    console.error(`Failed to set cookie ${c.name}:`, e.message);
  }
}

console.log('Cookie injection complete');
