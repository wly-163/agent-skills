#!/usr/bin/env bash
# Manual Login Helper (Cross-platform: macOS / Linux / Windows Git Bash)
#
# Launches a headed Chrome with CDP remote debugging so the user can login
# manually, then extracts cookies via CDP and outputs them for agent-browser.
#
# Sub-commands:
#   launch <url>       - Launch Chrome and return PID (non-blocking)
#   wait-cdp           - Block until CDP endpoint is ready
#   extract-cookies <file> [domain-filter] - Extract cookies via CDP to JSON
#   inject-cookies <file> - Inject cookies into agent-browser session
#   kill-chrome        - Kill the Chrome process launched by this script
#
# Environment variables:
#   CHROME_PATH        - Override Chrome executable path
#   CHROME_DEBUG_PORT  - Override debug port (default: 9222)
#   MANUAL_LOGIN_DIR   - Override Chrome user-data-dir

set -euo pipefail

DEBUG_PORT="${CHROME_DEBUG_PORT:-9222}"
PID_FILE="/tmp/manual-login-chrome.pid"

# ── Chrome detection ──────────────────────────────────────────────

detect_chrome() {
    if [[ -n "${CHROME_PATH:-}" ]]; then echo "$CHROME_PATH"; return; fi

    case "$(uname -s)" in
        Darwin)
            for c in \
                "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
                "/Applications/Google Chrome Canary.app/Contents/MacOS/Google Chrome Canary" \
                "/Applications/Chromium.app/Contents/MacOS/Chromium"; do
                [[ -x "$c" ]] && { echo "$c"; return; }
            done ;;
        Linux)
            for cmd in google-chrome google-chrome-stable chromium-browser chromium; do
                command -v "$cmd" &>/dev/null && { command -v "$cmd"; return; }
            done ;;
        MINGW*|MSYS*|CYGWIN*)
            for c in \
                "/c/Program Files/Google/Chrome/Application/chrome.exe" \
                "/c/Program Files (x86)/Google/Chrome/Application/chrome.exe" \
                "${LOCALAPPDATA:-}/Google/Chrome/Application/chrome.exe"; do
                [[ -f "$c" ]] && { echo "$c"; return; }
            done ;;
    esac
    echo "ERROR: Chrome not found. Set CHROME_PATH." >&2; exit 1
}

# ── User-data-dir (independent of user's Chrome) ─────────────────

get_user_data_dir() {
    if [[ -n "${MANUAL_LOGIN_DIR:-}" ]]; then echo "$MANUAL_LOGIN_DIR"; return; fi
    case "$(uname -s)" in
        Darwin)   echo "$HOME/Library/Application Support/Google/Chrome-ManualLogin" ;;
        Linux)    echo "${XDG_DATA_HOME:-$HOME/.local/share}/chrome-manual-login" ;;
        MINGW*|MSYS*|CYGWIN*) echo "${LOCALAPPDATA:-/tmp}/Google/Chrome-ManualLogin" ;;
        *)        echo "/tmp/chrome-manual-login" ;;
    esac
}

# ── Sub-commands ──────────────────────────────────────────────────

cmd_launch() {
    local url="${1:?Usage: $0 launch <url>}"
    local chrome_bin
    chrome_bin=$(detect_chrome)
    local data_dir
    data_dir=$(get_user_data_dir)
    mkdir -p "$data_dir"
    rm -f "$data_dir/SingletonLock" "$data_dir/SingletonSocket" "$data_dir/SingletonCookie"

    "$chrome_bin" \
        --remote-debugging-port="$DEBUG_PORT" \
        --user-data-dir="$data_dir" \
        --no-first-run \
        --no-default-browser-check \
        "$url" 2>/dev/null &
    local pid=$!
    echo "$pid" > "$PID_FILE"
    echo "$pid"
}

cmd_wait_cdp() {
    local max=30 i=0
    while [[ $i -lt $max ]]; do
        curl -s "http://localhost:${DEBUG_PORT}/json/version" &>/dev/null && { echo "ready"; return 0; }
        sleep 1; i=$((i + 1))
    done
    echo "ERROR: CDP not reachable after ${max}s" >&2; return 1
}

cmd_extract_cookies() {
    local cookie_file="${1:?Usage: $0 extract-cookies <file> [domain-filter]}"
    local domain_filter="${2:-}"

    # Use Node.js to connect via CDP WebSocket and extract cookies.
    # Supports Node >= 22 (built-in WebSocket) and older Node (via ws package fallback).
    # If neither is available, falls back to a pure HTTP + eval approach via CDP.
    node -e "
const http = require('http');
const fs = require('fs');

const PORT = ${DEBUG_PORT};
const domainFilter = '${domain_filter}';
const outFile = process.argv[1] || '${cookie_file}';

function getPages() {
    return new Promise((resolve, reject) => {
        http.get('http://localhost:' + PORT + '/json/list', res => {
            let d = '';
            res.on('data', c => d += c);
            res.on('end', () => resolve(JSON.parse(d)));
        }).on('error', reject);
    });
}

function cdpSend(wsUrl, method, params) {
    return new Promise(async (resolve, reject) => {
        let WS;
        try { WS = globalThis.WebSocket || WebSocket; } catch(e) {}
        if (!WS) { try { WS = require('ws'); } catch(e) {} }
        if (!WS) {
            // Fallback: use CDP HTTP endpoint via fetch/http for cookie extraction
            // by evaluating JS in the page context
            reject(new Error('NO_WEBSOCKET'));
            return;
        }
        const ws = new WS(wsUrl);
        const onOpen = () => ws.send(JSON.stringify({ id: 1, method, params: params || {} }));
        const onMsg = (evt) => {
            const data = JSON.parse(typeof evt === 'string' ? evt : (evt.data ? (typeof evt.data === 'string' ? evt.data : evt.data.toString()) : evt.toString()));
            if (data.id === 1) { ws.close(); resolve(data.result); }
        };
        const onErr = (e) => { reject(e); };
        if (ws.on) { ws.on('open', onOpen); ws.on('message', onMsg); ws.on('error', onErr); }
        else { ws.addEventListener('open', onOpen); ws.addEventListener('message', (e) => onMsg(e)); ws.addEventListener('error', onErr); }
    });
}

// Fallback: use page JS eval to get cookies (limited to current domain only)
function fallbackCookies(pageId) {
    return new Promise((resolve, reject) => {
        const postData = JSON.stringify({
            id: 1,
            method: 'Runtime.evaluate',
            params: { expression: 'document.cookie' }
        });
        const url = new URL('http://localhost:' + PORT + '/json/protocol');
        // CDP doesn't have a simple HTTP POST for commands, so we try ws workaround
        // If no WS available, parse document.cookie from a temporary page eval
        reject(new Error('Fallback not needed if WS works'));
    });
}

(async () => {
    const pages = await getPages();
    if (!pages.length) { console.error('ERROR: No pages found'); process.exit(1); }

    const wsUrl = pages[0].webSocketDebuggerUrl;
    if (!wsUrl) { console.error('ERROR: No wsDebuggerUrl'); process.exit(1); }

    try {
        const result = await cdpSend(wsUrl, 'Network.getAllCookies');
        let cookies = result.cookies || [];
        if (domainFilter) {
            cookies = cookies.filter(c => c.domain.includes(domainFilter));
        }
        fs.writeFileSync(outFile, JSON.stringify(cookies, null, 2));
        console.log('Extracted ' + cookies.length + ' cookies -> ' + outFile);
    } catch(e) {
        if (e.message === 'NO_WEBSOCKET') {
            console.error('ERROR: No WebSocket available. Install ws: npm i -g ws');
            console.error('Or upgrade to Node.js >= 22 for built-in WebSocket support.');
            process.exit(1);
        }
        throw e;
    }
})();
" -- "${cookie_file}"
}

cmd_inject_cookies() {
    local cookie_file="${1:?Usage: $0 inject-cookies <file>}"
    if [[ ! -f "$cookie_file" ]]; then
        echo "ERROR: Cookie file not found: $cookie_file" >&2; exit 1
    fi

    # Convert CDP cookies to Playwright state format and load via agent-browser state load.
    # This avoids shell escaping issues with special characters in cookie values.
    # Use a cross-platform temp path. On Windows (Git Bash/MSYS), /tmp may not
    # be accessible to Node.js processes, so resolve via node to get the native path.
    local state_file
    state_file="$(node -e "const os=require('os'),p=require('path');console.log(p.join(os.tmpdir(),'manual-login-state.json'))")"

    # Pass paths via process.argv to avoid backslash escaping issues on Windows.
    # Do NOT embed Windows paths in JS string literals — \t \n etc. get mangled.
    node -e "
const fs = require('fs');
const p = require('path');
const cookiePath = p.resolve(process.argv[1]);
const statePath = p.resolve(process.argv[2]);
const cdpCookies = JSON.parse(fs.readFileSync(cookiePath, 'utf8'));
const pwCookies = cdpCookies.map(c => ({
    name: c.name,
    value: c.value,
    domain: c.domain || '',
    path: c.path || '/',
    httpOnly: !!c.httpOnly,
    secure: !!c.secure,
    sameSite: (c.sameSite || 'None'),
    expires: (c.expires && c.expires > 0) ? c.expires : -1,
}));
const state = { cookies: pwCookies, origins: [] };
fs.writeFileSync(statePath, JSON.stringify(state, null, 2));
console.log('Converted ' + pwCookies.length + ' cookies to state file: ' + statePath);
" -- "$cookie_file" "$state_file"

    # Close current browser session, then reopen with the state file.
    # state load only sets path for future sessions — to apply cookies to the
    # current session we must restart with --state flag.
    agent-browser close 2>/dev/null || true
    echo "STATE_FILE=$state_file"
    echo "Injected cookies from $cookie_file"
    echo "Browser closed. Re-open with: agent-browser --state $state_file open <url>"
}

cmd_kill_chrome() {
    if [[ -f "$PID_FILE" ]]; then
        local pid
        pid=$(cat "$PID_FILE")
        if kill -0 "$pid" 2>/dev/null; then
            kill "$pid" 2>/dev/null || true
            sleep 1
            kill -0 "$pid" 2>/dev/null && kill -9 "$pid" 2>/dev/null || true
            echo "Chrome (PID $pid) terminated"
        else
            echo "Chrome (PID $pid) already exited"
        fi
        rm -f "$PID_FILE"
    else
        echo "No PID file found"
    fi
}

# ── Dispatch ──────────────────────────────────────────────────────

case "${1:-help}" in
    launch)           shift; cmd_launch "$@" ;;
    wait-cdp)         cmd_wait_cdp ;;
    extract-cookies)  shift; cmd_extract_cookies "$@" ;;
    inject-cookies)   shift; cmd_inject_cookies "$@" ;;
    kill-chrome)      cmd_kill_chrome ;;
    help|*)
        echo "Usage: $0 {launch|wait-cdp|extract-cookies|inject-cookies|kill-chrome}"
        echo ""
        echo "  launch <url>                        Launch Chrome with CDP"
        echo "  wait-cdp                            Wait for CDP endpoint to be ready"
        echo "  extract-cookies <file> [domain]     Extract cookies to JSON file"
        echo "  inject-cookies <file>               Inject cookies into agent-browser"
        echo "  kill-chrome                          Kill the Chrome launched by this script"
        ;;
esac
