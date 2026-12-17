---
name: sdd-global-init
description: "Manual trigger: /sdd-global-init"
model: opus
disable-model-invocation: true
---

# SDD Init Global — First-Time Global Spec Initialization

## Overview

Initialize the `spec/global/` knowledge base by scanning the project codebase and generating a full set of global documents (overview, architecture, constraints, features, index). Includes image illustrations for all documents.

**Announce at start:** "我正在使用 sdd-global-init 技能来初始化全局 spec。"

## Step 1: Existence Check

Check if `spec/global/` directory exists.

- **If it exists:** Display "全局 spec 目录已存在，无需重复初始化。如需修改全局文档，请使用 /sdd-global-change。" and **stop**.
- **If it does NOT exist:** proceed to Step 2.

## Step 2: Scan the Project

AI scans the project to build a comprehensive picture:
- **Tech stack:** package.json, requirements.txt, go.mod, Cargo.toml, etc.
- **Directory structure and module boundaries:** src/, components/, routes/, etc.
- **Routes / pages / API endpoints:** infer functional modules
- **README, CLAUDE.md, config files:** infer business goals, external dependencies
- **Docker / deployment config:** infer system boundaries and deployment topology
- **Framework choices, CI/CD setup, coding conventions**

## Step 3: Generate Outline and Confirm with User

Present an outline of ALL documents to be generated (directory structure + core points for each document). Use `AskUserQuestion` to let the user confirm or request modifications.

Outline format example:
```
📋 全局 Spec 初始化大纲

spec/global/
├── constraints.md — 项目架构约束
│   ├── 技术栈: TypeScript, React, Express...
│   ├── 架构决策: Monorepo, RESTful...
│   └── 编码规范 / 部署方式 / 安全约束
├── overview.md — 项目概述
│   ├── 项目目标: ...
│   ├── 核心用户: ...
│   ├── 系统边界: ...（外部依赖）
│   └── 核心业务流程: ...
├── architecture.md — 架构全景
│   ├── 系统组件图: ...
│   ├── 模块划分: ...
│   ├── 数据流: ...
│   └── 部署拓扑: ...
├── features.md — 已有功能清单
│   ├── 模块A: 功能点1, 功能点2...
│   ├── 模块B: 功能点1, 功能点2...
│   └── ...
├── index.md — 归档索引（空表）
├── images/ — 配图目录
└── domains/ — 领域目录（空）
```

Fill in the `...` placeholders with actual discovered information from the scan.

If user selects "需要调整", use `AskUserQuestion` to present common adjustment directions (e.g., "增加某个文档的内容", "删减某个文档", "修改某个文档的重点") — user can also type freely via "Other". Adjust the outline and re-confirm.

## Step 4: Generate All Documents

After user confirms the outline, generate ALL documents in one batch — no per-document confirmation.

Read each template from references/ and fill with discovered info:
1. Create `spec/global/`, `spec/global/domains/`, `spec/global/images/`, `spec/global/domains/images/` directories
2. Read [template-constraints](references/template-constraints.md) and use as template for `spec/global/constraints.md`. Use `"（未检测到）"` for dimensions that cannot be determined.
3. Read [template-overview](references/template-overview.md) and use as template for `spec/global/overview.md`
4. Read [template-architecture](references/template-architecture.md) and use as template for `spec/global/architecture.md`
5. Read [template-features](references/template-features.md) and use as template for `spec/global/features.md`
6. Read [template-index](references/template-index.md) and use as template for `spec/global/index.md`, with an empty feature table

**Clarification on constraints.md vs architecture.md:**
- **constraints.md** = "约束规则" — how things SHOULD be done (tech stack choices, coding conventions, API style rules, security constraints)
- **architecture.md** = "实际现状" — how the system IS actually organized (component diagram, module boundaries, data flow, deployment topology, external integration technical details)

**Image slots:** Every document template includes `![描述](./images/NN-type.png)` references where images should appear. Insert these references during doc writing based on the Image Trigger Rules in [image-rules](references/image-rules.md).

## Step 5: Synchronous Image Generation

Read [image-rules](references/image-rules.md) and execute the image generation flow.

## Step 6: Output Summary

Display a concise summary in Chinese:

```
✅ 全局 Spec 初始化完成

📁 生成目录: spec/global/
📝 生成的文件:
  - spec/global/index.md（归档索引）
  - spec/global/overview.md（项目概述）
  - spec/global/architecture.md（架构全景）
  - spec/global/features.md（已有功能清单）
  - spec/global/constraints.md（架构约束）
🖼️ 配图: X 张生成成功
  {或: 🖼️ 配图: X 张成功，Y 张失败（{失败文件列表}）}

如需修改全局文档，请使用 /sdd-global-change。
```

## Rules

- **One-time use** — if `spec/global/` already exists, refuse and stop
- **AI scans, human confirms outline** — present outline for user review before generating docs
- **All docs generated in one batch** — no per-document confirmation after outline approval
- **Use `/gen-image` skill** — do NOT inline gen-image logic, just call the skill
- **No git operations** — no branch, commit, merge, or push
- **Chinese output** — all user-facing messages in Chinese
- **English instructions** — SKILL.md internal logic in English
- **Global spec content in Chinese** — all generated document content written in Chinese
