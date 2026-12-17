# Image Generation Rules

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

## Style Mapping

| Image type | Style prefix | Aspect ratio |
|-----------|-------------|-------------|
| Architecture / data flow | Technical diagram, vector style | 16:9 |
| Feature relationship | Clean flat flowchart, minimal | 16:9 |
| Tech stack overview | Technical diagram, vector style | 16:9 |
| Concept illustration | Flat design, soft pastel | 1:1 or 16:9 |

## Image Output Directories

Determine output directory based on the source md file:
- Global docs (index/overview/architecture/features/constraints) → `spec/global/images/`
- Domain docs (domains/*.md) → `spec/global/domains/images/`

## Synchronous Image Generation Flow

### 1. Evaluate image requirements

For each modified document:
- Check if existing images are still accurate given the content changes
- Check if new content sections need images based on Image Trigger Rules
- Insert `![描述](./images/NN-type.png)` references where needed

### 2. Collect image manifest

Build a manifest of images to generate/regenerate:

```json
[
  {
    "description": "描述文字（用于图片生成 prompt）",
    "type": "architecture|feature-relationship|tech-stack|concept",
    "style": "根据 Style Mapping 确定",
    "aspect_ratio": "16:9 或 1:1",
    "output_path": "spec/global/images/NN-type.png（全局文档）或 spec/global/domains/images/NN-type.png（领域文档）"
  }
]
```

### 3. Generate images one by one

If the manifest is non-empty, iterate and generate images synchronously:

For each image in the manifest:
1. Display progress: `🖼️ 正在生成第 X/N 张：{description}...`
2. Call `/gen-image` skill with parameters: prompt={description + style prefix}, aspect_ratio, size=1K, output={output_path}
3. On success: display `✅ 已保存: {output_path}`
4. On failure: retry once. If still fails, display `⚠️ 生成失败: {description}，已跳过` and continue to next image

### 4. Display summary

After all images processed:
- All succeeded: `🖼️ 配图全部生成完成（{N} 张）`
- Some failed: `🖼️ 配图生成完成: {X} 张成功，{Y} 张失败`

If no images needed, skip entirely.

## Rules

- **Image generation is synchronous** — generate images one by one in the main flow with progress display
- **Smart regeneration** — only regenerate images when content changes make existing ones outdated
- **Use `/gen-image` skill** — do NOT inline gen-image logic, just call the skill
- **Image text in Chinese** — unless technical English terms
- **Image resolution: 1K** — draft quality
