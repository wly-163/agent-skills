---
name: sdd-archive
description: "Archive a completed feature spec to the global knowledge base. Extracts key decisions, updates constraints and domain indexes, then moves the feature directory to spec/archive/."
---

# SDD Archive — Feature Spec Archival + Domain Synthesis

## Overview

Archive a completed feature spec into the project's global knowledge base (`spec/global/`). This skill extracts key decisions from the feature's design doc AND actual code, performs incremental domain synthesis using a 4-section domain document structure, updates the global constraints and overview documents, then moves the entire feature directory to `spec/archive/`.

**Announce at start:** "我正在使用 sdd-archive 技能来归档 feature spec。"

**Manual trigger only** — this skill is never auto-invoked.

## Step 0: Model Check

Check whether the current model is Opus (check system prompt for model info). If NOT Opus, output the following plain text message and continue immediately (non-blocking):

```
⚠️ 当前模型不是 Opus，归档提取需要较强的理解和摘要能力，建议切换到 Opus。输入 /model 切换模型。
```

## Step 1: Prerequisite Check

Check if `spec/global/` directory exists.

- **If it does NOT exist:** Display "全局 spec 目录不存在，请先运行 /sdd-init-global 初始化。" and **stop**.
- **If it exists:** proceed to Step 2.

## Step 2: Feature Selection

1. Scan `spec/` for directories matching `feature_*` pattern
2. **Exclude:** `spec/archive/` and `spec/global/`
3. Sort by directory modification time (most recent first)
4. Present the **3 most recent** feature directories via `AskUserQuestion`:
   - Each option shows the directory name
   - User can type a custom path via "Other"
   - All question text in Chinese: "选择要归档的 feature："
5. Read the selected feature's `spec-design.md`

### Edge case: no feature directories found

Display: "未找到可归档的 feature 目录。`spec/` 下没有 `feature_*` 目录。"
Stop.

### Edge case: spec-design.md not found

Display: "所选 feature 目录中未找到 `spec-design.md`，无法提取摘要。请确认该 feature 已完成设计阶段。"
Stop.

## Step 3: Completion Check (Strict Mode)

Check the feature's completion status:

### 3.1 Check spec-plan.md

- Read `spec/{feature}/spec-plan.md` if it exists
- Count total checkboxes (`- [ ]` and `- [x]`) and completed checkboxes (`- [x]`)
- Calculate completion percentage

### 3.2 Check spec-human-verify.md

- Read `spec/{feature}/spec-human-verify.md` if it exists
- Check for `[!]` (failed) items and `[ ]` (pending) items
- Summarize: passed / failed / pending counts

### 3.3 Decision logic

- **All complete (plan 100% + verify all passed):** proceed silently
- **Partially complete or has failures:** display warning:
  ```
  ⚠️ 该 feature 尚未完全完成：
  - 执行计划完成度: XX%
  - 验收结果: X 通过 / Y 失败 / Z 待验收
  ```
  Use `AskUserQuestion`: 「继续归档」/「取消」
  - If cancel → stop
- **No plan or verify files:** display warning:
  ```
  ⚠️ 该 feature 缺少执行计划或验收文件，可能尚未经过完整 SDD 流程。
  ```
  Use `AskUserQuestion`: 「继续归档」/「取消」
  - If cancel → stop

## Step 4: Knowledge Extraction + User Confirmation

Read the feature's `spec-design.md` **AND scan actual code files** referenced in the design doc or related to the feature.

### 4.1 Information sources

- **spec-design.md:** Primary source for design decisions, architecture choices, trade-offs
- **Actual code files:** Scan implementation files to verify decisions and discover implementation details not captured in the design doc (e.g., actual file paths, component names, utility functions, patterns used)

### 4.2 One-line summary (一句话摘要)

A concise Chinese sentence (max 30 characters) describing what this feature does.

### 4.3 Key decisions (关键决策列表)

Extract 3-7 key technical or design decisions made in the feature. Each decision is a short bullet point, e.g.:
- 认证方式: JWT + Refresh Token
- 存储: Redis 缓存 token，PostgreSQL 存用户

Source decisions from BOTH spec-design.md and actual code patterns.

### 4.4 Domain classification (领域判断)

- Determine the **primary domain** (e.g., auth, marketplace, payment, user, notification, etc.)
- Identify **related domains** if the feature crosses domain boundaries
- Use lowercase English kebab-case for domain names

### 4.5 Present to user for confirmation

Display the extraction results and use `AskUserQuestion`: 「确认」/「需要修改」

If user selects "需要修改":
- Ask what to change (plain text)
- Apply modifications
- Re-confirm via `AskUserQuestion`

## Step 5: Constraint Evolution Check

1. Use the Skill tool to invoke `sdd-global-read` and load global context
2. Compare the feature's key decisions against existing constraints
3. Identify:
   - **New technologies/patterns** not in constraints (e.g., feature introduces Redis but constraints don't mention it)
   - **Conflicts** with existing constraints (e.g., feature uses GraphQL but constraints say RESTful)
   - **No changes** — feature aligns with all existing constraints

### If new technologies or conflicts found:

Display each finding:
```
🔍 约束演进检查：
- [新增] 缓存技术: Redis（当前约束中未记录）
- [冲突] API 风格: feature 使用 GraphQL，但约束记录为 RESTful
```

For each finding, use `AskUserQuestion`:
- **New technology:** 「更新约束」/「跳过（不更新）」
- **Conflict:** 「更新为新值」/「保留原值」/「两者并存」

Apply confirmed changes to `spec/global/constraints.md` and append the update footer:
```
---
*最后更新: YYYY-MM-DD — 由 {feature_directory_name} 归档时更新*
```

### If no changes:

Display: "约束检查通过，无需更新。"

## Step 5.5: Overview Documents Evolution Check

After constraint evolution check, perform a lightweight check on overview documents.

1. Use the Skill tool to invoke `sdd-global-read` and load global context (skip if already loaded in Step 5)
2. Compare the newly archived feature's key decisions and scope against these documents
3. Identify potential updates:
   - **New module or feature points** → update `features.md`
   - **New external dependency or system boundary change** → update `overview.md` and/or `architecture.md`
   - **Architecture change (new component, new data flow)** → update `architecture.md`

### If changes detected:

Display each finding:
```
🔍 概况文档演进检查：
- [features.md] 新增功能点: {description}
- [architecture.md] 新组件: {description}
- [overview.md] 新外部依赖: {description}
```

Use `AskUserQuestion` for each document that needs updating: 「更新」/「跳过」

For confirmed updates:
- Apply the changes to the corresponding document
- Update the footer with: `*最后更新: YYYY-MM-DD — 由 {feature_directory_name} 归档时更新*`

### If no changes:

Display: "概况文档检查通过，无需更新。"

## Step 6: Write Global Spec Files + Domain Synthesis

### 6.1 Update spec/global/index.md

Insert a new row at the **top** of the feature table (newest first):

```markdown
| [{feature_id}](../archive/{feature_dir}/) | {一句话摘要} | {primary_domain} | {YYYY-MM-DD} |
```

Update the domain index section at the bottom — add or update the domain entry with the correct feature count.

### 6.2 Update/Create domain file with 4-section structure

**File:** `spec/global/domains/{primary_domain}.md`

#### If the file doesn't exist — create new domain doc

Use the **Domain Doc Template** (see Templates section below) to create a new domain document with all 4 sections populated based on this feature.

#### If the file already exists — incremental synthesis

Perform incremental domain synthesis:

1. **Feature 附录:** Append the new feature entry under `## Feature 附录`
2. **领域综述:** Review and adjust the synopsis if the new feature changes the domain's scope, responsibilities, or boundaries
3. **核心流程:** Review and update core flows if the new feature adds or modifies workflows
4. **技术方案总结:** Review and update if the new feature introduces new tech choices, patterns, or changes existing ones

The goal is a **snapshot of current state** — NOT an evolution history. Each section should read as a coherent description of the domain as it is NOW, not a log of changes.

### 6.3 Micro domain merge detection

After determining the target domain, check if it has **≤2 features** (including the one being archived). If so:

1. Identify related domains that could absorb this domain
2. Present suggestion via `AskUserQuestion`:
   ```
   💡 领域 "{domain}" 目前仅有 {N} 个 feature，建议合并到 "{suggested_domain}" 领域。
   ```
   Options: 「合并」/「保持独立」

If user confirms merge:
- Move all feature entries from the small domain to the target domain
- Update the target domain's synopsis/flows/tech sections
- Delete the small domain file
- Update index.md domain references
- Update cross-references in other domain files

### 6.4 Cross-domain references

For each **related domain** (not the primary):
- Open/create `spec/global/domains/{related_domain}.md`
- Under `## 相关 Feature` section, add a cross-reference:

```markdown
- → [{primary_domain}.md#{feature_dir}](./{primary_domain}.md#{feature_dir}) — {一句话摘要}
```

## Step 7: Synchronous Image Generation

After writing/updating all global spec files, collect image requirements and generate images one by one.

### 7.1 Collect image manifest

Evaluate which documents were modified and need image updates:
- New or updated domain docs → domain overview image
- Updated index.md → domain topology image
- Updated constraints.md → tech stack image
- Any new content sections matching Image Trigger Rules → additional images

For each image needed, insert `![描述](./images/NN-type.png)` reference in the document if not already present, and add to the manifest:

```json
{
  "description": "描述文字（用于图片生成 prompt）",
  "type": "architecture|feature-relationship|tech-stack|concept",
  "style": "根据 Style Mapping 确定",
  "aspect_ratio": "16:9 或 1:1",
  "output_path": "spec/global/images/NN-type.png（全局文档）或 spec/global/domains/images/NN-type.png（领域文档）"
}
```

Determine output directory based on the source md file:
- Global docs (index/overview/architecture/features/constraints) → `spec/global/images/`
- Domain docs (domains/*.md) → `spec/global/domains/images/`

### 7.2 Smart regeneration check

- Only regenerate when content changes make existing images outdated
- If the images directory already has images and the corresponding document content hasn't meaningfully changed, skip regeneration
- When regenerating, overwrite the existing image file (same filename)

### 7.3 Synchronous image generation (if images needed)

If the manifest is non-empty, iterate the manifest and generate images one by one:

For each image in the manifest:
1. Display progress: `🖼️ 正在生成第 X/N 张：{description}...`
2. Call `/gen-image` skill with parameters: prompt={description + style prefix}, aspect_ratio, size=1K, output={output_path}
3. On success: display `✅ 已保存: {output_path}`
4. On failure: retry once. If still fails, display `⚠️ 生成失败: {description}，已跳过` and continue to next image

After all images processed, display summary:
- All succeeded: `🖼️ 配图全部生成完成（{N} 张）`
- Some failed: `🖼️ 配图生成完成: {X} 张成功，{Y} 张失败`

If no images needed, skip to Step 8.

## Step 8: Execute Archive

1. Create `spec/archive/` directory if it doesn't exist
2. Move the entire feature directory: `spec/{feature_dir}/` → `spec/archive/{feature_dir}/`
   - Preserve the original directory name
   - Use Bash `mv` command

## Step 9: Output Archive Summary

Display a concise summary in Chinese:

```
✅ 归档完成

📁 归档位置: spec/archive/{feature_dir}/
📝 更新的全局文件:
  - spec/global/index.md（新增条目）
  - spec/global/domains/{primary_domain}.md（领域综合更新）
  {- spec/global/domains/{related_domain}.md（新增交叉引用）  // only if applicable}
  {- spec/global/constraints.md（更新约束: ...）  // only if constraints changed}
  {- spec/global/overview.md（更新: ...）  // only if changed}
  {- spec/global/architecture.md（更新: ...）  // only if changed}
  {- spec/global/features.md（新增功能点: ...）  // only if changed}
🖼️ 配图: X 张生成成功
  {或: 🖼️ 配图: X 张成功，Y 张失败（{失败文件列表}）}
  {或: （无需更新配图）}
```

Do NOT perform any git operations.

## Templates

### Domain Doc Template (4-section structure)

```markdown
# {Domain} 领域

![{Domain} 领域概览](./images/{domain}-overview.png)

## 领域综述
{概念模型、核心职责、与其他领域的边界}

## 核心流程
{当前该领域的主要工作流，基于实际代码}

## 技术方案总结
{跨 feature 的技术选型汇总：存储方案、组件复用、设计模式}

## Feature 附录

### {feature_directory_name}
**摘要:** {一句话摘要}
**关键决策:** {bullet list}
**归档:** [链接](../../archive/{feature_dir}/)
**归档日期:** {YYYY-MM-DD}

---

## 相关 Feature
```

## Image Trigger Rules

### Mandatory triggers (always generate image)
- 3+ components interacting
- Multi-step flow/process
- Multi-branch decision logic
- System boundary/integration diagram
- Data flow across modules

### AI-supplemented (generate if content complexity warrants)
- Dense technical explanations
- Cross-domain relationships
- Before/after comparisons

### Style Mapping

| Image type | Style prefix | Aspect ratio |
|-----------|-------------|-------------|
| Architecture / data flow | Technical diagram, vector style | 16:9 |
| Feature relationship | Clean flat flowchart, minimal | 16:9 |
| Tech stack overview | Technical diagram, vector style | 16:9 |
| Concept illustration | Flat design, soft pastel | 1:1 or 16:9 |

## Rules

- **Manual trigger only** — never auto-invoked, user must run `/sdd-archive`
- **Prerequisite: spec/global/ must exist** — reject with "请先运行 /sdd-init-global" if not initialized
- **AI extracts, human confirms** — all extraction results are presented for user review before writing
- **Constraint conflicts require user decision** — never auto-resolve conflicts
- **Archive preserves original directory name** — no renaming
- **Index sorted by archive date descending** — newest entries at top
- **Cross-domain references** — features touching multiple domains get cross-references in related domain files
- **Domain docs are snapshots, not logs** — each section reads as current state, not evolution history
- **Incremental synthesis** — on archive, adjust existing domain doc sections (synopsis, flows, tech) based on new feature, don't just append
- **Code scanning** — knowledge extraction reads both spec-design.md AND actual code files
- **Micro domain merge** — suggest merging domains with ≤2 features, user confirms
- **Image generation is synchronous** — generate images one by one in the main flow with progress display
- **Smart regeneration** — only regenerate images when content changes make existing ones outdated
- **Use `/gen-image` skill** — do NOT inline gen-image logic, just call the skill
- **No git operations** — no branch, commit, merge, or push
- **Chinese output** — all user-facing messages in Chinese
- **English instructions** — SKILL.md internal logic in English
- **Global spec content in Chinese** — constraints.md, index.md, domains/*.md content written in Chinese
- **Images stored in `./images/` relative to the md file** — `spec/global/images/` for global docs, `spec/global/domains/images/` for domain docs
- **Image text in Chinese** — unless technical English terms
- **Image resolution: 1K** — draft quality
