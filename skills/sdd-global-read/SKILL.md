---
name: sdd-global-read
description: "Load project global context from spec/global/. Triggers when the user asks about project architecture, tech stack, global constraints, or existing features overview."
context: fork
agent: Explore
---

# SDD Global Read — Load Project Global Context

## Overview

Load the project's global context from `spec/global/` and output the full content so the calling context receives it. Runs in an Explore subagent (Haiku) for cost efficiency.

If `spec/global/` does not exist, output nothing and stop.

## Execution

1. Check if `spec/global/` directory exists
   - **If it does NOT exist:** output nothing and stop
   - **If it exists:** proceed to read files

2. **Load core documents** (always load, skip any that don't exist):
   a. `spec/global/constraints.md` — 架构约束（硬约束）
   b. `spec/global/architecture.md` — 架构全景（硬约束）
   c. `spec/global/features.md` — 已有功能清单（查重+复用）
   d. `spec/global/overview.md` — 项目概述（上下文背景）

3. **Load domain documents** (load all):
   a. Read `spec/global/index.md` to get the list of all domains
   b. Load ALL domain documents under `spec/global/domains/*.md`

4. **Output all content** — for each document read, output in this exact structure:

   ```
   === [file path] ===
   [full file content]
   ```

   Output all documents in the order listed above (core documents first, then index, then domain documents). Do NOT summarize or truncate — output the complete content of every file.

## Rules

- **Silent on missing directory** — if `spec/global/` doesn't exist, output nothing
- **Silent on missing files** — if individual files don't exist, skip them without any message
- **Priority order matters** — output constraints and architecture first as they are hard constraints
- **Full content output** — always output the complete file content, never summarize. The calling context needs the exact text for constraint compliance checks and design decisions
