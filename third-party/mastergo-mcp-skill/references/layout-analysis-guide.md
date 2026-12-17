# 布局分析指南

本文档详细说明如何从 DSL 坐标数据分析设计意图，并选择正确的 CSS 布局实现方式。

## 布局分析流程：从坐标数据到 CSS 实现

生成代码时，需要经过"收集数据 → 分析意图 → 选择方案"三个步骤。

---

## 步骤 1：收集坐标数据

**可用的数据来源（根据实际情况选择）：**
- `mcp__getSubLayers`: 获取所有子图层的位置、尺寸信息（适用于分析整体布局结构）
- `mcp__getDsl`: 获取组件内部元素的详细布局信息（适用于分析具体组件细节）

**需要收集的内容：**
- 每个元素的坐标 (x, y)
- 每个元素的尺寸 (width, height)
- 元素之间的相对位置关系

---

## 步骤 2：分析布局意图

**关键问题：这个元素在页面中扮演什么角色？**

### 2.1 主体结构元素（Header/Content/Footer/Sidebar）

**识别特征：**
- 宽度通常等于或接近父容器宽度
- Y 坐标呈规律递增（垂直堆叠）
- 高度固定或自适应内容

**布局判断：** 使用 **Flex/Grid 文档流布局**

**示例坐标：**
```
- header: (x: 0, y: 0, width: 1440, height: 80)
- content: (x: 0, y: 80, width: 1440, height: 920)
- footer: (x: 0, y: 1000, width: 1440, height: 100)

分析结果：
- X 坐标都是 0 → 左对齐
- 宽度都是 1440 → 填满父容器
- Y 坐标递增 → 垂直堆叠
```

**实现方式：**
```css
.page-container {
  display: flex;
  flex-direction: column;
  height: 100%;
}

.header { height: 80px; }
.content { flex: 1; }
.footer { height: 100px; }
```

---

### 2.2 内容区元素（列表、卡片、表单）

**识别特征：**
- 有规律的排列（垂直、水平、网格）
- 元素之间间距相等
- 对齐方式一致

**布局判断：** 使用 **Flex/Grid**

**垂直列表示例：**
```
坐标数据:
- Item1: (x: 24, y: 20)
- Item2: (x: 24, y: 90)
- Item3: (x: 24, y: 160)

分析结果:
- X 相同 (24px) → 左对齐
- Y 递增，间距 70px → 垂直堆叠
- 第一个元素 y=20 → 顶部 padding 20px
```

**实现方式：**
```css
.container {
  display: flex;
  flex-direction: column;
  gap: 70px;
  padding: 20px 0 0 24px;
}
```

**网格布局示例：**
```
坐标数据:
- Card1: (x: 0, y: 0, width: 200)
- Card2: (x: 220, y: 0, width: 200)
- Card3: (x: 440, y: 0, width: 200)
- Card4: (x: 0, y: 250)

分析结果:
- 3列网格
- 列间距 = 220 - 200 = 20px
- 行间距推算（需结合卡片高度）
```

**实现方式：**
```css
.container {
  display: grid;
  grid-template-columns: repeat(3, 200px);
  gap: 20px;
}
```

---

### 2.3 装饰性元素（背景图案、装饰线条）

**识别特征：**
- 坐标位置不规则（不在起点 0,0）
- 与其他元素可能重叠
- 通常不影响页面主体结构

**布局判断：** 使用 **绝对定位**

**示例坐标：**
```
页面元素:
- header: (x: 0, y: 0, width: 1440, height: 80)
- bg: (x: 359, y: 50, width: 692, height: 290)

分析结果:
- header 在起点 (0, 0) → 主体结构
- bg 在 (359, 50) → 不规则偏移 → 装饰元素
- bg 可能与其他元素重叠 → 需要脱离文档流
```

**实现方式：**
```css
/* 页面容器提供定位上下文 */
.page-container {
  position: relative;
  display: flex;
  flex-direction: column;
}

/* 装饰元素使用绝对定位 */
.bg-decoration {
  position: absolute;
  left: 359px;
  top: 50px;
  width: 692px;
  height: 290px;
  z-index: -1;  /* 确保在背景层 */
}
```

---

### 2.4 交互浮层（悬浮按钮、徽章、tooltip）

**识别特征：**
- 脱离正常布局流
- 悬浮在其他元素之上
- 有明确的层叠关系（z-index）

**布局判断：** 使用 **绝对定位 + z-index**

**示例：**
```css
.floating-button {
  position: fixed;
  right: 24px;
  bottom: 24px;
  z-index: 1000;
}

.badge {
  position: absolute;
  top: -8px;
  right: -8px;
  z-index: 1;
}
```

---

## 步骤 3：选择实现方案

根据步骤 2 的分析结果，选择合适的 CSS 布局方式：

| 布局意图             | 识别特征                                       | 推荐实现方式                                                           |
| -------------------- | ---------------------------------------------- | ---------------------------------------------------------------------- |
| 垂直堆叠             | Y 坐标递增，X 坐标相同/相近                    | `display: flex; flex-direction: column; gap: <间距>`                   |
| 水平排列             | X 坐标递增，Y 坐标相同/相近                    | `display: flex; flex-direction: row; gap: <间距>`                      |
| 网格布局             | 坐标呈规律的行列分布                           | `display: grid; grid-template-columns: ...`                            |
| 居中对齐             | 元素在父容器中心                               | `display: flex; justify-content: center; align-items: center`          |
| 两端对齐             | 元素在父容器两端                               | `display: flex; justify-content: space-between`                        |
| 均匀分布             | 元素之间间距相等                               | `display: flex; justify-content: space-around/space-evenly`            |
| 装饰元素             | 坐标不规则，与其他元素重叠                     | `position: absolute`                                                   |
| 交互浮层             | 脱离文档流，悬浮显示                           | `position: absolute/fixed` + `z-index`                                 |

---

## 完整示例：页面布局实现

**场景：从 getSubLayers 获取的坐标数据**
```
页面 (1440x1024):
- bg: (x: 359, y: 50, width: 692, height: 290)
- header: (x: 0, y: 0, width: 1440, height: 80)
- content: (x: 280, y: 151, width: 880, height: 600)
```

**分析过程：**

1. **bg (359, 50)**
   - 坐标不在起点 (359, 50) → 不规则偏移
   - 尺寸较大 (692x290) → 可能是大面积装饰背景
   - 与其他元素可能重叠 → 需要脱离文档流
   - **判断：** 装饰元素，使用 **绝对定位**

2. **header (0, 0)**
   - 在起点，宽度占满 → 页面顶部
   - 判断：文档流，固定高度

3. **content (280, 151)**
   - Y = 151，header 高度 80，间距 = 151 - 80 = 71px
   - X = 280，左侧内边距
   - 判断：文档流，计算内边距

**✅ 正确实现：**

```html
<div class="page-container">
  <!-- 装饰元素：绝对定位 -->
  <div class="bg-decoration">
    <svg>...</svg>
  </div>
  
  <!-- 主体结构：文档流 -->
  <header class="header">...</header>
  <main class="content">...</main>
</div>
```

```css
/* 页面容器 */
.page-container {
  display: flex;
  flex-direction: column;
  height: 100%;
  position: relative;  /* 为装饰元素提供定位上下文 */
}

/* 装饰元素：绝对定位 */
.bg-decoration {
  position: absolute;
  left: 359px;
  top: 50px;
  width: 692px;
  height: 290px;
  z-index: -1;
  pointer-events: none;  /* 不影响交互 */
}

/* 主体结构：文档流 */
.header {
  width: 100%;
  height: 80px;
  /* header 内部使用 Flex 布局 */
}

.content {
  flex: 1;
  width: 880px;
  margin: 71px auto 0;  /* 从坐标推算：上边距 71px，居中对齐 */
  /* 或者使用内边距：padding: 71px 280px 0; */
}
```

---

## 关键认知

**相对坐标是设计工具中的测量数据，不是实现指令**

相对坐标反映的是：
- ✅ 元素之间的**空间关系**
- ✅ 元素的**对齐方式**
- ✅ 元素的**间距规律**

相对坐标**不是**：
- ❌ 必须使用绝对定位的命令
- ❌ CSS 代码的直接映射

---

## 何时使用绝对定位？

**仅在以下场景使用 `position: absolute`：**

**1. 装饰性元素**
- ✅ 背景图案、装饰线条
- ✅ 不影响页面主体结构的元素

**2. 交互浮层**
- ✅ 浮动操作按钮（FAB）
- ✅ 角标、徽章（badge）
- ✅ 工具提示（tooltip）
- ✅ 下拉菜单（dropdown）
- ✅ 模态框遮罩层

**3. 明确的层叠效果**
- ✅ 需要使用 z-index 控制层级
- ✅ 元素需要重叠显示

**❌ 不应该使用绝对定位的场景：**
- 页面主体结构（Header/Content/Footer）
- 列表、卡片等内容区元素
- 导航栏、侧边栏
- 表单、表格

---

## 响应式考虑

在适当的情况下，使用相对单位（%、rem、em）代替固定的 px
使用 flex-wrap 或 grid-auto-flow 来实现自适应换行
使用媒体查询 @media 来适配不同的屏幕尺寸