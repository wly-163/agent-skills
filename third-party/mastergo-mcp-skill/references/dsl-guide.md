# MasterGo DSL 数据结构说明

本文档讲解 `mcp__getDsl` 返回的 DSL 数据结构，帮助你理解设计稿数据的组织方式。

## DSL 响应格式

调用 `mcp__getDsl` 后，返回的数据包含以下三个主要部分：

```json
{
  "dsl": { /* 设计数据 */ },
  "rules": [ /* 代码生成规则 */ ],
  "componentDocumentLinks": [ /* 组件文档链接 */ ]
}
```

### 1. dsl - 设计数据

设计数据是核心内容，包含样式定义和节点树：

```json
{
  "dsl": {
    "styles": {
      "paint_15:18544": { "value": ["#FCFCFF"] },
      "font_15:18129": { "value": { "family": "PingFang SC", "size": 14, ... } },
      "effect_88:21785": { "value": ["box-shadow: 0px 5px 24px 0px rgba(0, 0, 0, 0.08);"] }
    },
    "nodes": [
      {
        "type": "FRAME",
        "id": "951:09740",
        "name": "首页领域选择（公共）",
        "layoutStyle": {
          "width": 1440,
          "height": 1220,
          "relativeX": 0,
          "relativeY": 0
        },
        "fill": "paint_15:18544",
        "children": [ /* 嵌套的子节点 */ ]
      }
    ],
    "components": []
  }
}
```

### 2. rules - 代码生成规则

`rules` 是一个字符串数组，包含应该遵守的代码生成规则（如 Token 变量化、组件文档链接处理等）。

### 3. componentDocumentLinks - 组件文档链接

如果设计稿中使用了组件库，这里会包含组件文档的 URL 列表。

## DSL 数据结构详解

### 根结构

**dsl.styles** - 样式字典
- 包含颜色 (`paint_ID`)、字体 (`font_ID`) 和效果 (`effect_ID`) 的定义
- 节点通过引用 ID 来应用这些样式

**dsl.nodes** - 节点树
- 顶层节点数组，通常包含页面或主要容器
- 每个节点可以包含 `children` 数组，形成树形结构

**dsl.components** - 组件定义
- 可复用的组件定义（如适用）

### 节点类型 (type)

- **FRAME**: 图层
- **GROUP**: 分组
- **TEXT**: 文本
- **LAYER**: 普通层
- **SVG_ELLIPSE / PATH**: 矢量图形
- **COMPONENT**: 组件
- **RECTANGLE**: 矩形

### 布局属性 (`layoutStyle`)

布局属性位于 `layoutStyle` 对象中：

```json
"layoutStyle": {
  "width": 880,
  "height": 138,
  "relativeX": 16,
  "relativeY": 98
}
```

**坐标系统**

- **relativeX** 和 **relativeY** 是相对于**直接父元素**的位置偏移，而不是相对于整个画布的绝对坐标，这些值表示相对于其父元素左上角的偏移量
- 对于**查询返回的普通图层根节点**（即 `get_dsl` 返回的 `dsl.nodes[0]`），其 `layoutStyle` 中的坐标 **必定为 0**，因为它被视为本次查询结果的局部坐标系原点，**不代表**其在画布或父级中的实际位置。

**坐标的用途：**
- 帮助理解元素的空间位置关系
- 识别元素的排列方式（水平/垂直/网格）
- 分析元素之间的间距和对齐方式

### 样式引用机制

MasterGo DSL 使用**引用机制**来应用样式，而不是直接在节点中嵌入样式值。

#### 引用字段类型

节点可以包含以下引用字段：

| 字段 | 引用类型 | 说明 | 对应 CSS |
|------|---------|------|---------|
| fill | `paint_ID` | 填充色/背景色 | background-color, fill |
| font | `font_ID` | 字体样式 | font-family, font-size, line-height 等 |
| effect | `effect_ID` | 视觉效果 | box-shadow, filter 等 |
| strokeColor | `paint_ID` | 边框颜色 | border-color, stroke |

#### 样式解析流程

**步骤 1：** 找到节点的样式引用字段
```json
{
  "type": "FRAME",
  "fill": "paint_15:18544",
  "font": "font_15:18129",
  "effect": "effect_88:21785"
}
```

**步骤 2：** 在 `dsl.styles` 中查找对应的样式定义
```json
"styles": {
  "paint_15:18544": { "value": ["#FCFCFF"] },
  "font_15:18129": { 
    "value": { 
      "family": "PingFang SC", 
      "size": 14,
      "lineHeight": "20"
    } 
  },
  "effect_88:21785": { 
    "value": ["box-shadow: 0px 5px 24px 0px rgba(0, 0, 0, 0.08);"] 
  }
}
```

**步骤 3：** 将样式值转换为 CSS

#### 详细示例

**示例 1：解析颜色 (fill)**

节点数据：
```json
{
  "type": "FRAME",
  "fill": "paint_1:19091"
}
```

样式字典：
```json
"paint_1:19091": {
  "value": ["#1D2129"]
}
```

对应 CSS：
```css
background-color: #1D2129;
```

**示例 2：解析字体 (font)**

节点数据：
```json
{
  "type": "TEXT",
  "font": "font_15:18129",
  "content": "按钮文字"
}
```

样式字典：
```json
"font_15:18129": {
  "value": {
    "family": "PingFang SC",
    "size": 14,
    "lineHeight": "20",
    "weight": 400,
    "letterSpacing": 0
  }
}
```

对应 CSS：
```css
font-family: "PingFang SC";
font-size: 14px;
line-height: 20px;
font-weight: 400;
letter-spacing: 0;
```

**示例 3：解析效果 (effect)**

节点数据：
```json
{
  "type": "FRAME",
  "effect": "effect_88:21785"
}
```

样式字典：
```json
"effect_88:21785": {
  "value": [
    "box-shadow: 0px 5px 24px 0px rgba(0, 0, 0, 0.08);"
  ]
}
```

对应 CSS：
```css
box-shadow: 0px 5px 24px 0px rgba(0, 0, 0, 0.08);
```

**示例 4：解析边框 (strokeColor + strokeWidth)**

节点数据：
```json
{
  "type": "RECTANGLE",
  "strokeColor": "paint_2:20001",
  "strokeWidth": 2
}
```

样式字典：
```json
"paint_2:20001": {
  "value": ["#E5E6EB"]
}
```

对应 CSS：
```css
border: 2px solid #E5E6EB;
```

### 常见节点属性

除了 `type`、`layoutStyle` 和样式引用字段外，节点还可能包含：

| 属性 | 说明 | 示例 |
|------|------|------|
| id | 节点唯一标识符 | "951:09740" |
| name | 节点名称 | "首页头部" |
| content | 文本内容（TEXT 节点） | "按钮" |
| children | 子节点数组 | [...] |
| opacity | 不透明度 | 0.8 |
| visible | 是否可见 | true |
| strokeWidth | 边框宽度 | 2 |
| cornerRadius | 圆角半径 | 8 |

### 嵌套结构示例

```json
{
  "type": "FRAME",
  "id": "1:100",
  "name": "卡片容器",
  "layoutStyle": { "width": 300, "height": 200, "relativeX": 0, "relativeY": 0 },
  "fill": "paint_1:1001",
  "children": [
    {
      "type": "TEXT",
      "id": "1:101",
      "name": "标题",
      "layoutStyle": { "width": 260, "height": 24, "relativeX": 20, "relativeY": 20 },
      "font": "font_1:2001",
      "content": "这是标题"
    },
    {
      "type": "TEXT",
      "id": "1:102",
      "name": "描述",
      "layoutStyle": { "width": 260, "height": 60, "relativeX": 20, "relativeY": 60 },
      "font": "font_1:2002",
      "content": "这是描述文字"
    }
  ]
}
```
