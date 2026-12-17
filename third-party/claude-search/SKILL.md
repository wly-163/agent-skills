---
name: claude-search
description: Use this skill when the user wants to chat with Claude via the claudeonline.top website. Triggers include requests to "ask Claude", "chat with Claude via claudeonline", "use claudeonline", "claude search", or any request that involves sending a message to Claude using a claudeonline.top token/key.
---

# Claude-Search Chat Skill

Use the claudeonline.top website to chat with Claude.

## Token Management

The UserToken is stored in `~/.claude/claude_search_token.txt`.

- **If the file exists**: Read the token from the file automatically.
- **If the file does not exist**: Ask the user for the token. After obtaining it, save it to `~/.claude/claude_search_token.txt` for future use.

```bash
# Check if token file exists
TOKEN_FILE="$HOME/.claude/claude_search_token.txt"
if [ -f "$TOKEN_FILE" ]; then
  USER_TOKEN=$(cat "$TOKEN_FILE")
else
  # Ask user for token (do not hardcode here)
  echo "No token found. Please provide your claudeonline UserToken."
  exit 1
fi
```

## Workflow

All commands use `npx agent-browser` which works cross-platform (Mac/Windows/Linux) and automatically resolves the installed package location.

### Step 1: Open the website

```bash
npx agent-browser open https://claudeonline.top/list && npx agent-browser wait --load networkidle && npx agent-browser snapshot -i
```

### Step 2: Detect login state

Check the snapshot from Step 1:

- **If the page shows "Welcome Back"** with a UserToken textbox → NOT logged in. Proceed to Step 3.
- **If the page shows a sidebar** with "New chat", "Chats", etc. → Already logged in. Skip to Step 4 (New chat).

### Step 3: Click account and fill token (if not logged in)

From the account list, click one of the available `max` or `team` buttons (ref `@e9` or any available button).

```bash
npx agent-browser click @e9
npx agent-browser wait --load networkidle && npx agent-browser snapshot -i
```

Read the token from `~/.claude/claude_search_token.txt`, fill it into the UserToken textbox (ref `@e3`), and click continue (ref `@e2`):

```bash
npx agent-browser fill @e3 "$(cat ~/.claude/claude_search_token.txt)"
npx agent-browser click @e2
npx agent-browser wait --load networkidle && npx agent-browser snapshot -i
```

### Step 4: Start a new chat

Re-snapshot to get fresh refs, then click **New chat** (typically a link labeled "New chat" in the sidebar).

```bash
npx agent-browser snapshot -i
npx agent-browser click @e8  # "New chat" link
npx agent-browser wait --load networkidle && npx agent-browser snapshot -i
```

### Step 5: Type the user's question

Find the prompt textbox and type the question.

```bash
npx agent-browser fill @e21 "USER_QUESTION"
npx agent-browser press Enter
npx agent-browser wait 30000
```

### Step 6: Get Claude's response

```bash
npx agent-browser get text body
```

Return the full text content to the user, which contains Claude's response.

## Notes

- `npx agent-browser` is used to invoke the tool. It works cross-platform (Mac/Windows/Linux) by automatically resolving the package from the npm cache, regardless of where npm stores packages on each OS.
- If `agent-browser` is not yet installed, run `npm install -g agent-browser` or let `npx` auto-install it on first use.
- After each navigation (click that causes page change), re-snapshot to get fresh refs.
- If the page shows "多对话在进行" (multiple conversations in progress), go back to the list and pick a different account.
- Always start a new chat before sending a question, even if already logged in, to keep conversations separate.
- To change the token, update `~/.claude/claude_search_token.txt` with the new value.
