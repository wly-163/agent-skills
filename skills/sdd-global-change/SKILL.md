---
name: sdd-global-change
description: "Manual trigger: /sdd-global-change <requirements>"
model: opus
disable-model-invocation: true
---

# SDD Global Change — Natural Language Global Doc Modification

## Overview

Modify global spec documents (`spec/global/`) based on user's natural language requirements. Parses the request, presents a change plan for confirmation, executes modifications, and generates any needed images.

**Announce at start:** "我正在使用 sdd-global-change 技能来修改全局文档。"

**Usage:** `/sdd-global-change <natural language requirements>`

## Step 1: Prerequisite Check

Check if `spec/global/` directory exists.

- **If it does NOT exist:** Display "全局 spec 目录不存在，请先运行 /sdd-global-init 初始化。" and **stop**.
- **If it exists:** proceed to Step 2.

## Step 2: Parse User Requirements

Extract from the user's natural language input:
- **Target documents:** Which global docs need modification (overview.md, architecture.md, constraints.md, features.md, index.md, domains/*.md)
- **Change type:** Add, update, remove, or restructure content
- **Scope:** Specific sections or entire documents
- **Content details:** What exactly needs to change

If the user's requirements are ambiguous, use `AskUserQuestion` to clarify before proceeding.

## Step 3: Read Global Documents

Read the following core documents (skip any that don't exist):
1. `spec/global/constraints.md` — 架构约束（硬约束）
2. `spec/global/architecture.md` — 架构全景（硬约束）
3. `spec/global/features.md` — 已有功能清单（查重+复用）
4. `spec/global/overview.md` — 项目概述（上下文背景）
5. `spec/global/index.md` — to identify available domains

Based on the user's requirements, load relevant domain documents from `spec/global/domains/`. If relevance cannot be determined, load all domain documents.

No session deduplication — always re-read to ensure latest content.

After loading, focus analysis on:
- The directly targeted document(s)
- Related documents that might need consistency updates (e.g., changing architecture might affect constraints)

## Step 4: Present Change Plan

Display a structured change plan showing:
- Which documents will be modified
- What specific changes will be made to each document (add/update/remove which sections)
- Any cross-document consistency updates needed

Example format:
```
📋 变更计划

1. spec/global/architecture.md
   - [更新] 系统组件: 新增 Redis 缓存层描述
   - [更新] 数据流: 更新缓存读写路径

2. spec/global/constraints.md
   - [新增] 技术栈 > 缓存: Redis 6.x

3. spec/global/overview.md
   - （无需修改）
```

Use `AskUserQuestion`: 「确认执行」/「需要调整」

If user selects "需要调整", use `AskUserQuestion` to present common adjustment directions (e.g., "修改变更范围", "调整具体内容", "增加/减少涉及的文档") — user can also type freely via "Other". Adjust the plan and re-confirm.

## Step 5: Execute Modifications

Apply all confirmed changes:
1. Edit each targeted document using the Edit tool
2. Update the footer of each modified document:
   ```
   ---
   *最后更新: YYYY-MM-DD — 由 /sdd-global-change 更新*
   ```
3. Ensure cross-document consistency

## Step 6: Synchronous Image Generation

Read [image-rules](references/image-rules.md) and execute the image generation flow.

If no images needed, skip to Step 7.

## Step 7: Output Summary

Display a concise summary in Chinese:

```
✅ 全局文档修改完成

📝 修改的文件:
  - spec/global/architecture.md（更新: 系统组件、数据流）
  - spec/global/constraints.md（新增: 缓存技术栈）
🖼️ 配图: X 张生成成功
  {或: 🖼️ 配图: X 张成功，Y 张失败（{失败文件列表}）}
  {或: （无需更新配图）}
```

## Rules

- **Prerequisite: spec/global/ must exist** — reject if not initialized
- **Present change plan before executing** — never modify without user confirmation
- **Cross-document consistency** — when modifying one doc, check and update related docs
- **Use `/gen-image` skill** — do NOT inline gen-image logic, just call the skill
- **No git operations** — no branch, commit, merge, or push
- **Chinese output** — all user-facing messages in Chinese
- **English instructions** — SKILL.md internal logic in English
- **Global spec content in Chinese** — all document content written in Chinese
