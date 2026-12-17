---
name: mastergo-mcp-skill
description: MasterGo MCP 工具使用指南与代码生成规范。核心内容：详解如何使用 getDsl、getComponentLink 等工具获取设计数据；深度解析 DSL 结构含义；规定基于 DSL 生成代码时必须遵守的严格规则。适用于从 MasterGo 设计稿还原前端代码的场景，确保像素级精准还原。触发关键词:"MasterGo"、"设计稿还原"、"生成代码"、"组件开发"。
---

# MasterGo MCP Skill

## ⚠️ 重要：强制思维检查

本技能的核心是**判断逻辑**：

### 🚫 禁止的错误思维
- ❌ "DSL 有坐标 → 直接用 absolute"
- ❌ "这样写更简单 → 跳过类型判断"
- ❌ "看起来差不多 → 不做精确还原"

### ✅ 正确的思维流程
1. **看到 DSL 数据** → "这是什么类型的元素？"
2. **判断元素类型** → "装饰？覆盖层？主体内容？"
3. **选择定位方式** → "根据类型选择 absolute 或 Flexbox/Grid"
4. **编写代码** → "像素级还原，不擅自修改"

**核心原则：先判断，再实现；理解意图，不复制坐标。**

---

## 目标

本技能旨在实现从 MasterGo 设计文件生成像素级完美的前端代码。它提供：
- 获取设计数据 (DSL) 和组件文档的工具
- 解读设计意图和 DSL 结构的指南
- 确保准确实现的严格规则（含强制检查点）
- 验证输出质量的验证工作流

在使用 MasterGo 设计文件时使用此技能，以确保生成的代码与设计规范完全匹配。

---

## MasterGo MCP 工具概览

### 1. mcp__getDsl - 获取设计 DSL 数据

**适用场景：** 需要获取组件/页面设计数据作为代码生成的来源。

**参数：**
- `fileId` + `layerId`: 从 MasterGo URL 提取
- 或 `shortLink`: MasterGo 短链接 (例如 https://mastergo.com/goto/xxx)

**返回：**
- `dsl`: 完整的设计数据（层级、样式、布局、效果）
- `rules`: 代码生成规则（必须遵循）
- `componentDocumentLinks`: 组件文档链接（对每个链接调用 `mcp__getComponentLink`）

**⚠️ 关键：** 调用此工具后，在生成代码前使用 `read_file` 加载 `references/dsl-guide.md` 以理解 DSL 结构。

---

### 2. mcp__getComponentLink - 获取组件文档

**适用场景：** `mcp__getDsl` 返回非空的 `componentDocumentLinks` 数组。

**参数：**
- `url`: 来自 `componentDocumentLinks` 数组的 URL

**返回：** 组件使用文档和 API 规范。

**注意：** 对 `componentDocumentLinks` 中的**每个** URL 都要调用此工具。

---

### 3. mcp__getMeta - 获取网站元数据

**适用场景：** 构建完整网站（而非单个组件）。

**参数：**
- `fileId` + `layerId`

**返回：**
- `result`: 网站元数据（页面、路由、全局样式、关系）
- `rules`: 网站和页面分析规则（Markdown 格式）

**注意：** 遵循返回的规则来分析网站结构。

---

### 4. mcp__getSubLayers - 获取子图层

**适用场景：** 需要分析图层层级或遍历子元素。

**参数：**
- `fileId` + `layerId`: 父图层

**返回：**
- `parentLayer`: 父图层完整信息对象
  - `fileId`: 文件 ID
  - `layerId`: 图层 ID
  - 包含父图层的尺寸、样式、布局属性等
  - `styles`: 引用的样式对象（键为样式 ID，值为样式定义）
  - `children`: 空数组（已移除，避免冗余）
- `children`: 子图层数组，每个子图层包含：
  - `fileId`: 文件 ID
  - `layerId`: 子图层 ID
  - 包含该子图层的尺寸、样式、布局属性等
  - `styles`: 该子图层引用的样式对象
  - `children`: 空数组（仅返回直接子元素，不递归）
- `totalCount`: 直接子图层总数

**关键理解：**
- 布局属性是**用于布局意图分析的测量值**，而非直接的 CSS 定位指令
- 分析意图：垂直堆叠？水平排列？装饰？主体结构？

**调用 getSubLayers 后，必须输出 ASCII 布局图：**

```
Page Layout (1440x1024)
┌─────────────────┐
│ header (80h)    │ ← Fixed height
├─────┬───────────┤
│ sb  │ content   │ ← Flex horizontal
│240w │ flex:1    │
└─────┴───────────┘
│ footer (100h)   │
└─────────────────┘

💡 Layout: Flex vertical + Flex horizontal
```

---

### 5. mcp__getComponentGenerator - 获取组件开发工作流

**适用场景：** 用户明确提到 'Generator' 且提供了设计链接/fileId/layerId。

**参数：**
- `fileId` + `layerId`

**返回：**
- `action`: 固定为 "create_files"
- `files`: 需要创建的文件对象数组，每个对象包含：
  - `path`: 文件路径（如 `.mastergo/component-workflow.md`）
  - `content`: 文件内容（直接写入文件）
  - `encoding`: 编码（通常为 'utf-8'）
- `instructions`: 下一步操作的详细指导步骤数组
- `fileList`: 所有待创建文件的路径列表（方便概览）
- `summary`: 生成内容的统计摘要（包含 workflowFile, componentSpecFile, imageCount 等）

**操作：** 自动创建 `files` 数组中的所有文件，然后遵循 `instructions` 中的步骤。

---

## 使用工作流

### 基础组件/页面开发

#### 第1步：获取设计数据
- 调用 `mcp__getDsl` 获取 DSL 数据

#### 第2步：理解 DSL 结构
- 使用 `read_file` 加载 `references/dsl-guide.md`
- 使用 `read_file` 加载 `references/code-generation-rules.md`

#### 第3步：【强制】元素类型判断与定位决策
**⚠️ 在编写任何 CSS 定位代码前，必须完成此判断！**

**3.1 元素类型判断**

对当前要实现的元素进行分类：

```
当前元素：___________

这是什么类型？
□ 装饰性元素（背景、图案、装饰线、渐变层）
□ 交互式覆盖层（FAB、tooltip、dropdown、modal）
□ 主体内容（header、nav、content、footer、card、list、表单）
```

**3.2 定位方式决策**

根据元素类型选择定位方式：

| 元素类型 | 定位方式 | 理由 |
|---------|---------|------|
| 装饰性元素 | `position: absolute` ✅ | 不影响主要布局流 |
| 交互式覆盖层 | `position: absolute/fixed` ✅ | 需要浮动在内容之上 |
| 主体内容 | Flexbox/Grid ✅ | **禁止绝对定位** ❌ |

**3.3 坐标数据的正确理解**

DSL 中的坐标（relativeX/relativeY）是**测量数据**，用于：
- ✅ 理解元素间的空间关系
- ✅ 分析排列方式（垂直/水平/网格）
- ✅ 计算间距和对齐方式

**不是** CSS 定位指令：
- ❌ 禁止直接转换为 `position: absolute; left: Xpx; top: Ypx;`
- ❌ 坐标 ≠ 绝对定位

#### 第4步：检查组件文档
如果 `componentDocumentLinks` 不为空，对每个 URL 调用 `mcp__getComponentLink`

#### 第5步：生成代码
遵循"代码生成规则"（必须先通过第3步的判断）

#### 第6步：验证代码
使用验证清单

---

## 代码生成规则

> ⚠️ **编码前加载详细规则**  
> 使用 `read_file` 加载 `references/code-generation-rules.md` 获取完整规则解释。

### ⚠️ 编码前核心检查（Pre-Coding Check）

在编写任何 CSS 定位代码前，必须完成以下判断：

#### 先回答这些问题

**Q1: 当前元素是什么类型？**
- [ ] 装饰性元素（背景、图案、装饰线）
- [ ] 交互式覆盖层（FAB、tooltip、modal）
- [ ] 主体内容（header、card、list、表单）

**Q2: 根据类型，应该用什么定位方式？**
- 装饰性元素 → `position: absolute` ✅
- 交互式覆盖层 → `position: absolute/fixed` ✅
- 主体内容 → Flexbox/Grid ✅ | `position: absolute` ❌

**Q3: DSL 数据有坐标，我该怎么办？**
- ❌ 错误：直接转换为 `left: Xpx; top: Ypx;`
- ✅ 正确：理解空间关系，用于分析布局意图

**Q4: 我理解坐标的真正含义了吗？**
- 坐标 = 测量数据（元素间的距离、对齐方式）
- 坐标 ≠ CSS 指令

#### 🔒 决策规则

```
看到 DSL 坐标
    ↓
先判断：这是什么元素？
    ↓
├─ 装饰元素 → position: absolute ✅
├─ 覆盖层 → position: absolute/fixed ✅
└─ 主体内容 → Flexbox/Grid ✅（禁止 absolute）
    ↓
理解坐标含义（间距、对齐、排列）
    ↓
编写代码
```

#### ✅ 检查通过标准

只有当你能清楚回答上述问题后，才能开始编写代码。

---

### 5 条强制规则摘要

**规则 1：理解 DSL 结构**
- 加载并阅读 `references/dsl-guide.md`
- 理解坐标系（测量数据 vs 布局意图）
- 解析样式引用机制 (`fill`/`font`/`effect` → `dsl.styles`)

**规则 2：像素级还原**
- 所有视觉细节必须完全匹配（颜色、字体、尺寸、效果、边框）
- 组件层级和顺序必须匹配 DSL 数据
- 不允许近似值或"差不多"
- 严禁添加或生成任何注释到 CSS 代码，包括但不限于样式 ID，设计工具的内部标识符等注释

**规则 3：禁止擅自修改**
- 未经用户明确请求，切勿修改设计元素
- 切勿添加、删除或简化元素
- 切勿进行"优化"或"改进"
- 如发现问题，先询问用户

**规则 4：使用语义化布局**
- 理解设计意图，使用现代 CSS 布局（Flexbox/Grid）实现
- 参考 `references/layout-analysis-guide.md` 获取详细分析工作流
- 仅对装饰元素和交互式覆盖层使用 `position: absolute`
- 主体结构（页头/内容/页脚）应使用文档流

**规则 5：自适应根容器**
- 切勿在页面根容器上设置固定宽度/高度
- 使用 `width: 100%` 和 `height: 100%`
- 应用根图层的背景色

---

## 代码验证

### 快速验证清单

生成代码后，立即检查：

- [ ] 已加载并理解 `references/dsl-guide.md`
- [ ] 所有视觉细节完全匹配（颜色、字体、尺寸、效果）
- [ ] 无擅自修改
- [ ] 主体结构使用 Flexbox/Grid，绝对定位仅用于装饰
- [ ] 根容器无固定尺寸

### 深度验证（当发现问题时）

**如果用户明确要求：**
- "像素级还原"
- "严格遵守设计"
- "100% 准确"
- 或类似的高保真要求

→ 使用 `read_file` 加载 `references/verification-checklist.md` 进行全面验证。

---

## 快速参考查询

当需要特定信息时，使用 `grep_search` 快速定位内容：

**DSL 结构查询：**
```
grep_search('relativeX|absoluteX|paint_|effect_|font_', 'references/dsl-guide.md')
```

**布局规则查询：**
```
grep_search('Flex|Grid|absolute|装饰元素|主体结构', 'references/layout-analysis-guide.md')
```

**代码生成规则查询：**
```
grep_search('规则 1|规则 2|Rule 1|Rule 2|Pixel-perfect', 'references/code-generation-rules.md')
```

**错误案例查询：**
```
grep_search('错误场景|正确实现|common mistake', 'references/common-mistakes.md')
```

**验证查询：**
```
grep_search('检查清单|checklist|验证|verification', 'references/verification-checklist.md')
```

---

## 何时加载参考文档

在特定工作流阶段加载参考文件：

**代码生成前：**
- 加载 `references/dsl-guide.md` 理解 DSL 结构
- 加载 `references/code-generation-rules.md` 审查所有 5 条规则

**布局分析期间：**
- 加载 `references/layout-analysis-guide.md` 获取决策框架

**验证失败时：**
- 加载 `references/verification-checklist.md` 进行详细检查

**遇到错误时：**
- 加载 `references/common-mistakes.md` 进行故障排除

---

## 常见错误规避

> 💡 **快速提示** - `references/common-mistakes.md` 中有完整错误案例

### ❌ 错误 1：直接将设计坐标转换为绝对定位

**典型错误思维：**
```
看到 DSL 数据：
{
  "layoutStyle": {
    "width": 880,
    "height": 138,
    "relativeX": 0,
    "relativeY": 0
  }
}

↓ 错误思维：有坐标 = 用绝对定位

.container-2470 {
  position: absolute;
  left: 280px;
  top: 151px;
}
```

**为什么错了？**
1. **跳过了元素类型判断** - 没问"这是什么元素？"
2. **混淆了坐标的含义** - 坐标是测量数据，不是 CSS 指令
3. **违反了规则4** - 主体内容不应使用绝对定位

**正确思维流程：**
```
看到 DSL 数据
    ↓
问：这是什么元素？
    ↓
答：主体内容（卡片）
    ↓
判断：主体内容 → 禁止绝对定位 → 用 Flexbox/Grid
    ↓
理解坐标：表示元素离父容器的距离 → 用 margin/padding 实现
    ↓
编写代码
```

**正确实现：**
```css
/* ✅ 使用 Flexbox + margin */
.main-page {
  display: flex;
  flex-direction: column;
  padding: 151px 280px; /* 根据坐标分析得出的间距 */
}

.container-2470 {
  width: 880px;
  /* 在文档流中，不使用绝对定位 */
}
```

**🔑 关键点：**
- 坐标帮助你理解**间距**和**对齐**
- 但不是让你写 `position: absolute`
- 先判断类型，再选择布局方式

---

❌ **错误 2：** 混淆 `getSubLayers` 位置与 `getDsl` 根位置  
✅ **正确：** `getSubLayers` = 页面中的元素位置；`getDsl` = 局部坐标原点

❌ **错误 3：** 对主体结构元素使用绝对定位  
✅ **正确：** 对页头/内容/页脚使用 Flexbox/Grid

❌ **错误 4：** 为页面根容器设置固定尺寸  
✅ **正确：** 使用 `width: 100%` 和 `height: 100%`

---

## 总结

**开发工作流：**
1. 调用 `mcp__getDsl` → 获取设计数据
2. 加载 `references/dsl-guide.md` → 理解结构
3. 加载 `references/code-generation-rules.md` → 审查规则
4. 分析布局意图（如需要，使用 `references/layout-analysis-guide.md`）
5. 遵循 5 条强制规则生成代码
6. 使用快速清单进行验证（或用 `references/verification-checklist.md` 进行深度验证）

**核心原则：**
- 像素级还原（不妥协）
- 无擅自修改
- 语义化布局（理解意图，而非复制坐标）
- 结构使用文档流，装饰使用绝对定位
- 自适应根容器

**记住：** 按需加载参考文件，使用 grep 快速查找。