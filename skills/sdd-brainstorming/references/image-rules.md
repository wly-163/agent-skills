# Image Generation Rules

## Two-Tier Trigger System

AI decides which sections need images — no user confirmation needed, no upper limit on image count.

### Mandatory (MUST generate)

- UI/UX content: page layouts, interaction flows, wireframes
- Data flow: multi-system or multi-module data flow diagrams
- State machines: state transition diagrams
- System architecture: component/service architecture diagrams

### Suggested (AI judges based on information density)

- 3+ entities interacting, or conditional branches / state transitions present
- A concept described in 8-10+ lines of pure text without visual aids
- Nested lists, multi-layer tables, or other complex structured data

## Image Type Style Mapping

| Image type | Style prefix | Aspect ratio |
|-----------|-------------|-------------|
| UI interaction flow | Clean flat flowchart, minimal | `16:9` |
| Page layout / wireframe | Figma-style wireframe | `3:4` or `9:16` (portrait) / `16:9` (landscape) |
| Architecture / data flow | Technical diagram, vector style | `16:9` |
| Concept illustration | Flat design, soft pastel | `1:1` or `16:9` |
| State machine / state transition | Clean flat state diagram, rounded nodes with arrows, minimal | `16:9` |
| Entity-relationship diagram | Technical ER diagram, vector style, standard entity notation | `16:9` |

## Generation Workflow

1. **While writing** spec-design.md, insert `![描述](./images/NN-type.png)` placeholder references at positions that need images (per trigger rules above)
2. **Collect image specs** as you write — for each placeholder, record: description, image type, style prefix, aspect ratio
3. **After writing the doc**, **synchronously** generate each image by calling `/gen-image` in sequence; output `✅ NN-type.png 已生成` after each success; on failure, output `⚠️ NN-type.png 生成失败，已跳过` and continue

## Common Parameters

- Text in images: add constraint `Text labels in Simplified Chinese unless technical English terms`
- Resolution: `1K` (draft quality)
- Aspect ratio: AI selects from table above based on content type
- Naming: `NN-type.png` (e.g. `01-flow.png`, `02-wireframe.png`, `03-state.png`, `04-er.png`)
- Output path: `spec/feature_YYYYMMDD_FNNN_topic/images/NN-type.png`
