---
name: fast-nexus-nl2cypher
description: "Use when you need to understand code relationships — who calls a function, what imports a module, how classes inherit, where the entry points are, or what the call chain looks like between two functions. Prefer this over grep for structural/relationship queries about the code knowledge graph. Examples: \"Who calls this function?\", \"What imports this module?\", \"Show the call chain from A to B\", \"Find all subclasses of X\", \"What are the entry points?\", \"帮我查一下谁调用了这个函数\", \"哪些文件导入了这个模块\", \"查找所有类\", \"找出入口函数\""
disable-model-invocation: true
---

# fast-nexus nl2cypher — 自然语言转 Cypher 查询

将自然语言代码查询需求转换为代码知识图谱的 Cypher 语句，然后通过 `fast-nexus cypher` 执行。

## When to Self-Invoke (Proactive Triggers)

Claude Code 应在以下场景**主动触发**此 skill（无需等待用户指令）：

1. **代码探索时** — 需要了解函数调用关系、模块依赖时，优先使用图谱查询而非 grep
2. **修改代码前** — 需要找到即将修改的函数的所有调用者
3. **回答架构问题时** — 用户问"X 怎么工作的"，需要追踪调用链或导入层次
4. **调试时** — 追踪错误传播路径，查找异常来源

### 工具选择决策树

| 场景 | 使用 |
|------|------|
| 需要理解代码关系（调用/导入/继承） | 此 skill (nl2cypher) |
| 已有现成 Cypher 查询 | `/fast-nexus-cypher` 直接执行 |
| 文本搜索（变量名、字符串字面量） | grep/Glob（图谱不索引文本内容） |

## Graph Schema

### Node Labels

| Label | Description | Key Properties |
|-------|-------------|----------------|
| `Function` | 函数/箭头函数 | `name`, `filePath`, `startLine`, `endLine` |
| `Class` | 类定义 | `name`, `filePath` |
| `Method` | 类方法 | `name`, `filePath`, `className` |
| `Interface` | 接口定义 | `name`, `filePath` |
| `File` | 源文件 | `path`, `language` |
| `Community` | 功能区域/聚类 | `name`, `cohesion` |
| `Process` | 执行流程 | `name` |

### Relationship Types

所有关系使用统一的 `CodeRelation` 标签，通过 `type` 属性区分：

| type | Meaning | Example |
|------|---------|---------|
| `CALLS` | 函数调用 | `(fnA)-[:CodeRelation {type: 'CALLS'}]->(fnB)` |
| `IMPORTS` | 模块导入 | `(fileA)-[:CodeRelation {type: 'IMPORTS'}]->(fileB)` |
| `EXTENDS` | 类继承 | `(child)-[:CodeRelation {type: 'EXTENDS'}]->(parent)` |
| `IMPLEMENTS` | 接口实现 | `(class)-[:CodeRelation {type: 'IMPLEMENTS'}]->(iface)` |
| `DEFINES` | 文件定义符号 | `(file)-[:CodeRelation {type: 'DEFINES'}]->(fn)` |
| `MEMBER_OF` | 聚类成员 | `(fn)-[:CodeRelation {type: 'MEMBER_OF'}]->(community)` |
| `STEP_IN_PROCESS` | 流程步骤 | `(fn)-[:CodeRelation {type: 'STEP_IN_PROCESS'}]->(process)` |

## Cypher Syntax Rules

**关键**: 代码知识图谱的关系必须写成 `[:CodeRelation {type: 'XXX'}]`，不能简写为 `[:CALLS]`。

```cypher
-- ✅ 正确
MATCH (a)-[:CodeRelation {type: 'CALLS'}]->(b) RETURN a, b

-- ❌ 错误 — 会返回空结果
MATCH (a)-[:CALLS]->(b) RETURN a, b
```

## Index Pre-check (MUST run first)

在执行任何查询之前，**必须**先检查当前项目的代码索引是否存在：

```bash
projectName=$(basename "$(git rev-parse --show-toplevel 2>/dev/null)")
ls ~/.fast-nexus/"$projectName"/.gitnexus/ 2>/dev/null
```

- 如果 `.gitnexus/` 目录**不存在** → **立即停止**，告知用户：
  > 当前项目尚未建立代码索引，请先运行 `/fast-nexus-analyze` 生成索引后再查询。
- 如果目录存在 → 继续执行下方 Workflow

## Workflow

1. 运行 Index Pre-check 确认索引存在
2. 理解用户的自然语言查询意图
3. 根据 Schema 构造 Cypher 语句
4. 用 `fast-nexus cypher '<query>'` 执行（Windows 上用双引号）
5. 解读 JSON 结果并向用户展示

## Translation Patterns

### 查找函数的调用者 — "谁调用了 X" / "find callers of X"

```bash
fast-nexus cypher 'MATCH (caller)-[:CodeRelation {type: "CALLS"}]->(fn {name: "functionName"}) RETURN caller.name, caller.filePath'
```

### 查找函数调用了谁 — "X 调用了什么" / "what does X call"

```bash
fast-nexus cypher 'MATCH (fn {name: "functionName"})-[:CodeRelation {type: "CALLS"}]->(callee) RETURN callee.name, callee.filePath'
```

### 查找调用链 — "从 A 到 B 的调用路径" / "call chain from A to B"

```bash
fast-nexus cypher 'MATCH path = (a {name: "startFn"})-[:CodeRelation {type: "CALLS"}*1..5]->(b {name: "endFn"}) RETURN [n IN nodes(path) | n.name] AS chain'
```

### 查找文件导入关系 — "哪些文件导入了 X" / "what imports X"

```bash
fast-nexus cypher 'MATCH (importer)-[:CodeRelation {type: "IMPORTS"}]->(target:File {path: "src/module.mjs"}) RETURN importer.path'
```

### 查找类的所有方法 — "X 类有哪些方法" / "methods of class X"

```bash
fast-nexus cypher 'MATCH (c:Class {name: "ClassName"})-[:CodeRelation {type: "DEFINES"}]->(m:Method) RETURN m.name'
```

### 查找类继承关系 — "谁继承了 X" / "subclasses of X"

```bash
fast-nexus cypher 'MATCH (child)-[:CodeRelation {type: "EXTENDS"}]->(parent {name: "ParentClass"}) RETURN child.name, child.filePath'
```

### 查找接口实现 — "谁实现了 X 接口" / "implementations of X"

```bash
fast-nexus cypher 'MATCH (cls)-[:CodeRelation {type: "IMPLEMENTS"}]->(iface {name: "InterfaceName"}) RETURN cls.name, cls.filePath'
```

### 查找入口函数 — "没有调用者的函数" / "entry points"

```bash
fast-nexus cypher 'MATCH (fn:Function) WHERE NOT ()-[:CodeRelation {type: "CALLS"}]->(fn) RETURN fn.name, fn.filePath'
```

### 查找叶子函数 — "不调用任何函数的函数" / "leaf functions"

```bash
fast-nexus cypher 'MATCH (fn:Function) WHERE NOT (fn)-[:CodeRelation {type: "CALLS"}]->() RETURN fn.name, fn.filePath'
```

### 统计每个文件的符号数 — "每个文件有多少函数" / "symbols per file"

```bash
fast-nexus cypher 'MATCH (f:File)-[:CodeRelation {type: "DEFINES"}]->(s) RETURN f.path, count(s) AS symbolCount ORDER BY symbolCount DESC'
```

### 查找某个功能区域的成员 — "X 聚类包含什么" / "members of cluster X"

```bash
fast-nexus cypher 'MATCH (s)-[:CodeRelation {type: "MEMBER_OF"}]->(c:Community {name: "clusterName"}) RETURN s.name, labels(s)[0] AS type, s.filePath'
```

### 查找执行流程的所有步骤 — "X 流程的步骤" / "steps in process X"

```bash
fast-nexus cypher 'MATCH (s)-[:CodeRelation {type: "STEP_IN_PROCESS"}]->(p:Process {name: "processName"}) RETURN s.name, s.filePath ORDER BY s.startLine'
```

### 查找所有节点 — "列出所有函数/类/接口"

```bash
fast-nexus cypher 'MATCH (n:Function) RETURN n.name, n.filePath LIMIT 20'
fast-nexus cypher 'MATCH (n:Class) RETURN n.name, n.filePath'
fast-nexus cypher 'MATCH (n:Interface) RETURN n.name, n.filePath'
```

### 模糊搜索 — "名字包含 auth 的函数"

```bash
fast-nexus cypher 'MATCH (fn:Function) WHERE fn.name CONTAINS "auth" RETURN fn.name, fn.filePath'
```

## Tips

- 结果为空时，先用 `MATCH (n) RETURN labels(n), count(n)` 确认图中有哪些节点类型
- 用 `LIMIT` 限制返回数量，避免大量输出
- 调用链查询的深度 `*1..5` 可调整，太深会很慢
- 属性名不确定时用 `MATCH (n:Function) RETURN n LIMIT 1` 看一个完整节点的所有属性
