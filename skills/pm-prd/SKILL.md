---
name: pm-prd
description: "Generate a formal PRD from direction + exploration reports — the third and final stage in the PM pipeline (pm-brainstorming → pm-exploration → pm-prd). Use this skill when a PM has both a direction document (01-direction.md) and exploration reports (02-exploration/) and needs to produce a formal Product Requirements Document. Triggers on phrases like 'generate PRD', 'write PRD', 'create requirements doc', '生成 PRD', '写 PRD', '需求文档', '产品需求文档', or any request to synthesize brainstorming direction and code exploration into a finalized PRD. Also trigger when the user references '03-prd' or asks to complete the PM pipeline."
disable-model-invocation: true
---

# PM PRD: From Direction + Exploration to Formal PRD

## Overview

Synthesize the brainstorming direction (`01-direction.md`) and source code exploration reports (`02-exploration/`) into a formal Product Requirements Document. The PRD follows the organization's standard template structure — covering business context, user flows, functional requirements with field-level detail, non-functional requirements, testing guidance, and interface design.

The output is `{需求名称}/03-prd.md` — a comprehensive, stakeholder-ready document that bridges product intent and technical reality.

Key mechanics:
- Main agent reads upstream files, consolidates information, and interacts with PM via AskUserQuestionTool
- Technical findings from exploration reports are translated to business language in the main body, with technical detail preserved in the "涉及接口" section
- PM reviews the PRD outline before full generation, then reviews the final document

## Checklist

Create a task for each step and complete them in order:

0. **Model check** — detect if current model is Opus; if not, suggest switching (non-blocking)
1. **Select requirement** — scan current directory for folders with `02-exploration/` but no `03-prd.md`
2. **Load upstream files** — read `01-direction.md` and all `02-exploration/` reports
3. **Synthesize and outline** — merge direction + exploration into a PRD outline; present to PM for confirmation
4. **PM interview** — ask targeted questions to fill gaps not covered by upstream files (field logic, business rules, non-functional requirements)
5. **Generate PRD** — write `03-prd.md` using the template, filling in all sections
6. **PM final review** — present the complete PRD summary, let PM confirm or request changes
7. **Complete** — suggest PDF conversion

## Process Detail

### Step 0: Model Check

Check system prompt for model info. If not Opus, output:
```
⚠️ 当前模型不是 Opus，建议切换到 Opus 以获得最佳 PRD 生成质量。输入 /model 切换模型。
```
Continue regardless — this is non-blocking.

### Step 1: Select Requirement

Scan the current directory for requirements ready for PRD generation:

1. Walk all subdirectories
2. Find folders that have `02-exploration/` directory but do NOT have `03-prd.md`
3. These are "PRD-ready" requirements

**If multiple requirements found:**
- List them as AskUserQuestionTool options (show folder name + first heading from `01-direction.md`)
- If more than 4, show the 4 most recent + allow "Other" input

**If exactly one found:**
- Present it for confirmation via AskUserQuestionTool

**If none found:**
- Check for requirements with `01-direction.md` but no `02-exploration/`:
  - If found: output "找到待探索的需求但尚未完成源码探索。请先使用 pm-exploration skill 完成探索。"
  - If not found: output "未找到可生成 PRD 的需求。请先使用 pm-brainstorming skill 创建需求方向，再用 pm-exploration skill 完成探索。"
- Stop execution

From this point on, all file operations happen within `{需求名称}/`.

### Step 2: Load Upstream Files

Read the full upstream document chain:

**From `01-direction.md`:**
- 问题背景 → feeds "二. 背景与目标"
- 目标用户 → feeds "二. 业务目标" Who/What/Why
- 核心场景 → feeds "三. 整体流程" and "四. 功能性需求"
- 需求要点 (P0/P1/P2) → feeds "四. 功能性需求" priority structure
- 范围边界 → feeds boundary scenarios
- 成功指标 → feeds "二. 核心指标"
- 约束与依赖 → feeds "六. 非功能性需求"

**From `02-exploration/` (all 6 reports):**
- `exploration-report.md` → overall context and key findings
- `feasibility.md` → feeds "技术可行性" notes and reuse opportunities; informs field logic (what fields exist in current system, what needs adding)
- `impact-analysis.md` → feeds "五. 测试建议" and non-functional considerations
- `call-chain.md` → feeds "八. 涉及接口" and sequence diagram design
- `risks.md` → feeds "五. 异常场景关注点" and "六. 高可用要求"
- `implementation-hints.md` → feeds interface list, scope estimate, and phasing suggestions

Store extracted content organized by PRD section for use in Steps 3-5.

### Step 3: Synthesize and Outline

Build a PRD outline by mapping upstream content to the PRD template structure. The outline must be detailed enough for the PM to catch directional problems early — a vague 5-line summary delays corrections to Step 6, wasting effort.

Present to PM via AskUserQuestionTool:

```
基于方向文档和探索报告，PRD 大纲如下：

**背景:** {1-2 sentence summary from direction}
**技术可行性:** {one-line from exploration: 可行/部分可行/有风险}

**功能模块规划:**

| 模块 | 优先级 | 核心字段/能力 | 信息来源 |
|------|--------|-------------|---------|
| {module 1} | P0 | {2-3 key fields or capabilities} | {方向文档 / 探索报告 / 待确认} |
| {module 2} | P0 | {2-3 key fields or capabilities} | {方向文档 / 探索报告 / 待确认} |
| {module 3} | P1 | {2-3 key fields or capabilities} | {方向文档 / 探索报告 / 待确认} |

**预计涉及接口:** {count} 个（{new count} 新增，{modify count} 修改）

以上模块划分和字段方向是否合理？
```

The "核心字段/能力" column is crucial — it lets PM see, at outline stage, what the AI plans to put in each module's field logic table. If a module is wrong or missing key fields, PM can correct now rather than after the full PRD is written.

Options:
- "大纲合理，继续生成" — proceed to Step 4
- "需要调整" — PM provides feedback; revise outline and re-present

### Step 4: PM Interview

Ask targeted questions via AskUserQuestionTool to fill information gaps. The upstream files cover "what" and "whether it's feasible" but typically lack:

**Business rules** that aren't captured in direction or exploration:
- Specific field validation rules, default values, data formats
- Button behavior and state transitions
- Permission and role requirements
- Error handling preferences (what message to show users)

**Non-functional details:**
- Expected user scale and concurrency
- Performance requirements (response time targets)
- Security requirements (encryption, data masking)
- Monitoring and tracking needs

Ask max 2 related questions at a time. Use multiple-choice options when possible (e.g., "用户规模大约是？" with options "< 100", "100-1000", "1000-10000", "> 10000"). Skip questions where the answer is clearly derivable from upstream files.

If the PM says "不确定" or "后面再定", mark the relevant PRD fields as TBD and move on — don't block PRD generation on incomplete answers.

### Step 5: Generate PRD

Read the template from `assets/03-prd-template.md` and fill in each section:

#### Section Mapping

| PRD Section | Primary Source | Secondary Source |
|------------|---------------|-----------------|
| 一. 版本历史 | Leave empty (PM maintains) | — |
| 二. 背景与目标 | 01-direction.md: 问题背景, 目标用户, 成功指标 | exploration-report.md: key findings |
| 三. 整体流程 | 01-direction.md: 核心场景 | call-chain.md: translated to business flow |
| 四. 功能性需求 | 01-direction.md: 需求要点 (P0/P1/P2) | feasibility.md: reusable features; implementation-hints.md: core files |
| 五. 测试建议 | impact-analysis.md: affected modules | risks.md: business risks |
| 六. 非功能性需求 | 01-direction.md: 约束与依赖 | PM interview answers; risks.md: performance risks |
| 七. 监控与埋点 | PM interview answers | impact-analysis.md: external service calls |
| 八. 涉及接口 | call-chain.md: key function paths | implementation-hints.md: core modification files |

#### Translation Rules for Technical Content

The PRD is a business document. Technical findings from exploration reports must be translated:

| Technical finding | PRD expression |
|------------------|---------------|
| "需要修改 `AuthService.validateToken()`" | "需要调整登录验证逻辑" |
| "影响 12 个文件，跨 3 个模块" | "改动范围中等，涉及用户管理、权限和通知三个业务模块" |
| "存在 N+1 查询风险" | "大量用户同时使用时可能出现性能问题，需要优化" |
| "需要新增 migration 脚本" | "需要对数据库做一次结构调整（不影响现有数据）" |
| "调用 `OrderService.create()` → `InventoryService.reserve()`" | "创建订单时自动预留库存" |

**Exception: "八. 涉及接口" section retains technical detail** — interface paths, request methods, and field names are kept as-is because this section is consumed by developers.

#### Field Logic & Button Logic Generation

For each functional module in section "四. 功能性需求":

1. **Derive fields** from exploration findings:
   - `feasibility.md`'s "现有功能复用" table → existing fields and their types
   - `implementation-hints.md`'s "核心修改文件" → new fields suggested by implementation direction
   - `01-direction.md`'s "需求要点" → business-required fields

2. **Fill field logic table** with best-effort inference:
   - Field name, type, and validation rules inferred from the codebase (via exploration)
   - Default values and control logic from business rules (via PM interview)
   - Mark uncertain fields with `TBD` in the control logic column

3. **Fill button logic table** from scenario analysis:
   - Derive buttons from user flows (submit, save draft, approve, reject, etc.)
   - Describe each button's behavior including state changes and validation triggers

4. **Annotate inference source** for every non-trivial field/button entry. PM needs to know what was confirmed vs. what was guessed:

   | Source | Annotation | Example |
   |--------|-----------|---------|
   | PM explicitly stated | (no annotation needed) | "下拉选择：是、否" |
   | Inferred from exploration report | `（推断自源码）` | "字符串，最大 200（推断自源码）" |
   | Inferred from direction file | `（推断自需求方向）` | "必填（推断自需求方向）" |
   | Unknown / insufficient info | `TBD` | "TBD — 待 PM 补充" |

   Annotations go in the "字段控制/取值逻辑" column (for fields) or "按钮逻辑说明" column (for buttons). This lets the PM quickly scan which cells need their confirmation vs. which are already solid.

If information is genuinely insufficient for a particular function's field/button tables, output the table structure with a single row: `| — | TBD — 待 PM 补充 | ... |`

#### Writing the Document

Write `03-prd.md` to `{需求名称}/03-prd.md`.

### Step 6: PM Final Review

Present a structured summary of the generated PRD via AskUserQuestionTool:

```
PRD 已生成，以下是概要：

**需求:** {title}
**功能模块:** {count} 个（{module names}）
**字段逻辑表:** {count} 个功能已填充，{count} 个标记为 TBD
**涉及接口:** {count} 个（{new count} 新增，{modify count} 修改）

请审阅完整文档：`{path to 03-prd.md}`
```

Options:
- "确认，继续完成" — proceed to Step 7
- "需要修改" — PM provides feedback; apply changes to `03-prd.md` and re-present summary

### Step 7: Complete

Output completion message:
```
✅ PRD 已写入 `{需求名称}/03-prd.md`

包含 {module count} 个功能模块，{interface count} 个接口。

{如有 TBD 项目: "⚠️ 有 {count} 个 TBD 项目需要后续补充，可直接编辑 03-prd.md。"}

💡 **建议下一步：** 使用 pdf skill 将 PRD 转换为 PDF 格式，便于分享和评审。
```

Do NOT commit to git.

## Gotchas

**Exploration reports are incomplete or have "未完成" markers.**
`pm-exploration` may have degraded due to timeout, leaving some dimensions marked "⚠️ 未完成探索" or "⚠️ 自动探索未能完成此维度". Don't skip those sections in the PRD — instead, use what information IS available from the direction file and PM interview. Mark derived content as "基于方向文档推导，未经源码验证" so the PM knows the confidence level. For the "涉及接口" section, if `call-chain.md` is incomplete, ask the PM via AskUserQuestionTool whether they want to leave this section as TBD or provide interface information manually.

**Direction file and exploration report conflict.**
The direction file represents PM intent; the exploration report represents technical reality. When they conflict (e.g., PM wants feature X but exploration says it's infeasible), surface the conflict explicitly in the PRD rather than silently choosing one side. In "二. 背景与目标", state the original intent. In "四. 功能性需求", describe what's actually achievable. Add a note: "⚠️ 原始需求 {X} 经源码探索评估为{部分可行/不可行}，已调整为 {adjusted requirement}。"

**PRD becomes too long.**
A comprehensive PRD with multiple functional modules, each having field/button logic tables, can exceed 500 lines. This is acceptable — the PRD template is inherently detailed. However, don't pad sections. If a module has no button logic (e.g., it's a display-only dashboard), omit the button logic table rather than filling it with "无". If non-functional requirements aren't relevant (e.g., no special security needs), write "无特殊要求" in one line.

**PM provides incomplete interview answers.**
If the PM defers decisions ("后面再定", "不确定"), respect it — use TBD markers and move on. A PRD with some TBD items is better than no PRD. Track TBD count and surface it in the completion summary so the PM knows what needs follow-up.

**A functional module has too many unknowns to write useful field logic.**
During Step 5, if a functional module's field/button logic tables would be almost entirely TBD (more than 70% of rows), this signals that the upstream exploration didn't cover this module deeply enough. Instead of writing a skeleton table, pause and use AskUserQuestionTool:

```
功能模块 "{module name}" 的字段逻辑信息不足，大部分需要标记为 TBD。建议：
```
Options:
- "标记 TBD，后续补充" — write the skeleton, continue with other modules
- "我来补充关键字段" — PM provides the core field definitions inline; fill the table from their input
- "回到 pm-exploration 针对性补充" — pause PRD generation; output which specific area needs deeper exploration: "建议回到 pm-exploration，针对 {module name} 模块做一次补充探索。探索方向：{suggested exploration focus, e.g., '查看该模块的数据库表结构和现有页面字段'}。完成后重新运行 pm-prd 即可继续。"

The third option costs one extra exploration round but can dramatically improve PRD quality for complex modules. Only offer it when the exploration gap is significant — if just 1-2 fields are unknown, TBD is fine.

**Requirement has 01-direction.md but exploration was skipped.**
Some PMs might want to write a PRD without doing source code exploration (e.g., for a new system with no existing code). In this case, Step 1 won't find any matching requirements. If the PM explicitly requests PRD generation for a requirement with only `01-direction.md`, proceed with a reduced PRD: skip "八. 涉及接口" (no exploration data to derive interfaces), mark "技术可行性" sections as "未进行源码探索" and focus on business requirements. Use AskUserQuestionTool to confirm this reduced-scope approach.

## Bundled Resources

### Assets
- `assets/03-prd-template.md` — Full PRD template following the organization's standard structure. Contains 8 major sections: 版本历史, 背景与目标, 整体流程, 功能性需求 (with field/button logic tables), 测试建议, 非功能性需求, 监控与埋点, 涉及接口.

## Key Principles

- **Use AskUserQuestionTool for ALL PM interactions** — never use plain text questions
- **Business language in the PRD body** — translate technical findings; only "涉及接口" retains code-level detail
- **Fill detail where possible, TBD where not** — AI should infer field logic and button logic from exploration data; mark uncertain items as TBD rather than leaving blanks; always annotate inference source so PM knows what's confirmed vs. inferred
- **Version history is PM-owned** — leave section 一 empty; the PM maintains change tracking
- **Chinese output** — all PRD content and user-facing text in Chinese
- **Don't auto-commit** — never commit to git
- **Two-stage review** — outline confirmation (Step 3) + final review (Step 6)
- **Pipeline completion** — this is the final pipeline stage; suggest PDF conversion at completion, not another pipeline skill
- **Surface conflicts, don't hide them** — when direction and exploration disagree, state both perspectives
- **Templates are guides, not rigid forms** — omit irrelevant subsections rather than filling with "无"
