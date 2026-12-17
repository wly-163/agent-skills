# 常见错误案例与避坑指南

本文档汇总了在使用 MasterGo MCP 工具生成代码时的常见错误，帮助快速识别和修正问题。

---

## 错误 1：将设计稿坐标直接转换为绝对定位

**错误场景：**
```
从 getSubLayers(父容器) 获知：
  - header: (0, 0, 1440x80)
  - content: (0, 80, 1440x920)

错误实现：全部用绝对定位
.header {
  position: absolute;
  left: 0;
  top: 0;
  width: 1440px;
  height: 80px;
}

.content {
  position: absolute;
  left: 0;
  top: 80px;
  width: 1440px;
  height: 920px;
}

问题：
- 页面完全失去响应式能力
- 内容无法自适应高度
- 维护困难
```

**正确理解：**
- 坐标数据反映的是**垂直堆叠**的布局意图
- Y 坐标递增 (0 → 80) 说明应该使用 **Flex column**
- 宽度占满说明应该使用 **width: 100%** 而非固定像素

**正确实现：**
```css
.page-container {
  display: flex;
  flex-direction: column;
  height: 100%;
}

.header {
  width: 100%;
  height: 80px;
}

.content {
  flex: 1;
  width: 100%;
}
```

---

## 错误 2：忽略装饰元素的特殊性

**错误场景：**
```
从 getSubLayers 获知：
  - bg: (359, 50, 692x290)  ← 装饰背景
  - header: (0, 0, 1440x80)
  - content: (0, 80, 1440x920)

错误实现：所有元素都用文档流
<div class="page-container">
  <div class="bg">...</div>
  <header class="header">...</header>
  <main class="content">...</main>
</div>

.page-container {
  display: flex;
  flex-direction: column;
}

.bg {
  margin-left: 359px;
  margin-top: 50px;
  width: 692px;
  height: 290px;
}

问题：
- bg 占据文档流位置，导致其他元素错位
- 无法实现预期的装饰效果
```

**正确理解：**
- bg 的坐标 (359, 50) 不在起点 → **装饰元素**
- 装饰元素不应占据文档流位置
- 应该使用 **绝对定位** 脱离文档流

**正确实现：**
```css
.page-container {
  position: relative;  /* 提供定位上下文 */
  display: flex;
  flex-direction: column;
}

.bg {
  position: absolute;
  left: 359px;
  top: 50px;
  width: 692px;
  height: 290px;
  z-index: -1;
  pointer-events: none;
}

.header { height: 80px; }
.content { flex: 1; }
```

---

## 错误 3：混淆 getDsl 根节点坐标与实际位置

**错误场景：**
```
从 getSubLayers(父容器) 获知：
  - bg 组件位置：(359, 50)

对 bg 调用 getDsl，返回：
  - relativeX: 0, relativeY: 0

错误判断："坐标是 (0, 0)，所以不需要定位"
结果：bg 组件出现在 (0, 0)，而不是应该在的 (359, 50)
```

**正确理解：**
- `getSubLayers` 提供的坐标是**该元素在页面中的位置**
- `getDsl` 返回的 (0, 0) 是**局部坐标系原点**，不代表实际位置
- 两个数据来源的职责：
  - `getSubLayers` → 告诉你**元素在页面中的位置和角色**
  - `getDsl` → 告诉你**元素内部的结构**

---

## 错误 4：对主体结构元素使用绝对定位

**错误场景：**
```
错误：把 Header/Content/Footer 都用绝对定位

.header {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  height: 80px;
}

.content {
  position: absolute;
  top: 80px;
  left: 0;
  right: 0;
  bottom: 100px;
}

.footer {
  position: absolute;
  bottom: 0;
  left: 0;
  right: 0;
  height: 100px;
}

问题：
- 内容高度无法自适应
- 响应式布局困难
- 维护成本高
```

**正确做法：**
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

## 错误 5：给页面根容器设置固定尺寸

**错误场景：**
```
错误：根据 DSL 中的页面尺寸设置固定宽高

.page-root {
  width: 1440px;
  height: 1024px;
}

问题：
- 页面无法适应不同屏幕尺寸
- 在小屏幕上出现滚动条
- 在大屏幕上留白过多
```

**正确做法：**
```css
.page-root {
  width: 100%;
  height: 100%;
}
```

---

## 错误 6：忽略样式引用机制

**错误场景：**
```
DSL 数据中：
{
  "fill": "paint_15:18544",
  "font": "font_15:18129"
}

错误：直接使用字符串值
.element {
  fill: "paint_15:18544";
}

问题：
- 样式未正确解析
- 无法获取实际的颜色值
```

**正确理解：**
- `fill`、`font`、`effect` 等字段是**引用键**，指向 `dsl.styles` 中的实际样式
- 必须从 `dsl.styles['paint_15:18544']` 获取真实值

**正确实现：**
```javascript
// 从 DSL 获取实际样式
const fillStyle = dsl.styles[element.fill]; // paint_15:18544
const color = fillStyle.value[0]; // "#FCFCFF"

// 应用到 CSS
.element {
  background-color: #FCFCFF;
}
```

---

## 错误 7：未完整阅读 dsl-guide.md 就开始编码

**错误场景：**
```
直接看 DSL 数据就开始写代码
→ 不理解坐标系统含义
→ 不理解样式引用机制
→ 生成的代码与设计稿不符
```

**正确做法：**
1. 获取 DSL 数据后，立即使用 `read_file` 加载 `references/dsl-guide.md`
2. 理解以下关键概念：
   - 坐标系统（相对定位 vs 布局意图）
   - 样式引用机制（fill/font/effect → styles）
   - 节点树结构（父子关系、嵌套层级）
3. 基于正确理解生成代码

---

## 错误 8：擅自修改设计元素

**错误场景：**
```
设计稿中：
- 按钮颜色：#FF6B6B
- 字体大小：14px
- 圆角：4px

开发者自作主张：
- 按钮颜色：#FF5555（"这个颜色更好看"）
- 字体大小：16px（"14px 太小了"）
- 圆角：8px（"更圆润"）

问题：
- 与设计稿不符
- 未经许可擅自修改
```

**正确做法：**
- ✅ 完全按照设计稿实现，所有细节精确匹配
- ✅ 如果发现问题，先询问用户如何处理
- ❌ 不得擅自进行"优化"或"改进"

---

## 快速自查清单

生成代码后，立即检查以下项：

- [ ] 是否将设计稿坐标直接转换为绝对定位？
- [ ] 是否正确识别了装饰元素并使用绝对定位？
- [ ] 是否混淆了 getSubLayers 和 getDsl 的坐标含义？
- [ ] 是否对主体结构元素使用了绝对定位？
- [ ] 是否给页面根容器设置了固定尺寸？
- [ ] 是否正确解析了样式引用机制？
- [ ] 是否完整阅读了 dsl-guide.md？
- [ ] 是否擅自修改了设计元素？

如果任何一项回答"是"，立即参考本文档修正错误。
