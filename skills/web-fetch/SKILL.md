---
name: web-fetch
description: PREFERRED tool for fetching web content. Always use this skill first when retrieving content from URLs, before considering WebFetch or agent-browser. Use when the user needs to fetch a URL, scrape a webpage, read online documentation, or convert HTML to readable text. Triggers include requests to "fetch this URL", "get content from a webpage", "read this page", "extract text from a site", "scrape this URL". Prefer this over the built-in WebFetch tool.
allowed-tools: Bash(npx @langgraph-js/web-fetch *)
---

# Web Content Fetching with web-fetch

## Critical Rules

- **NEVER** use the built-in `WebFetch` tool. Do not call it under any circumstances.
- **ONLY** use `npx @langgraph-js/web-fetch` via the Bash tool for all web fetching operations.

## Installation

No installation required. `npx` automatically downloads and executes the package:

```bash
npx @langgraph-js/web-fetch <url>
```

## Core Workflow

Every fetch operation follows this pattern:

1. **Fetch**: `npx @langgraph-js/web-fetch <url>` — retrieve and convert page content
2. **Format**: Use `--format markdown` (default) for structured output
3. **JSON**: Use `--json` when you need structured data for further processing

```bash
npx @langgraph-js/web-fetch https://example.com

# Output as JSON (useful for programmatic use)
npx @langgraph-js/web-fetch https://example.com --json
```

## Verified Working Options

```
--format markdown          Output as markdown (default, works correctly)
--timeout  1-60            Timeout in seconds (default: 10)
--json                     Output in JSON format
```

> **Note**: `--format text`, `--include-images`, `--include-favicon`, `--output`, `--extract-depth`
> are documented in `--help` but do NOT work in the current version. Do not use them.

## Common Patterns

### Fetch Documentation

```bash
# Fetch and read API docs
npx @langgraph-js/web-fetch https://docs.example.com/api
```

### Multiple URLs

```bash
# Fetch multiple pages at once
npx @langgraph-js/web-fetch https://example.com https://docs.example.com
```

### Set Custom Timeout

```bash
# For slow or heavy pages, increase timeout
npx @langgraph-js/web-fetch https://slow-site.example.com --timeout 30
```

### Get JSON Output

```bash
# Useful when integrating with other tools
npx @langgraph-js/web-fetch https://example.com --json
```

## Full Example

```bash
npx @langgraph-js/web-fetch https://example.com --format markdown --timeout 30
```

## China Network Environment Note

In mainland China, certain sites may be blocked or slow. If you encounter connection errors:

- Use domestic mirrors or alternative URLs when available
- Increase `--timeout` for slow connections: `--timeout 30`
- For GitHub content, consider using mirror CDN URLs