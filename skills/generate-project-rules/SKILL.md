---
name: generate-project-rules
description: 生成全面规范的项目架构与代码规范文档。当用户需要为项目创建开发规范、编码标准、架构文档、技术规范时使用此技能。触发关键词：项目规范、代码规范、开发规范、架构文档、编码标准、项目文档、技术规范、团队开发指南。支持前端（Vue/React/Angular）、后端（Node/Java/Python）、全栈等各类项目。
---

# 项目规范生成器

## 概述

为任意类型的项目生成全面、规范的架构与代码规范文档，作为团队开发的权威指南。

## 工作流程

```
┌─────────────────────────────────────────────┐
│  Step 1: 收集项目信息                        │
│  ► 项目类型、技术栈、架构模式                 │
├─────────────────────────────────────────────┤
│  Step 2: 分析项目结构                        │
│  ► 读取配置文件、目录结构、依赖信息           │
├─────────────────────────────────────────────┤
│  Step 3: 生成规范文档                        │
│  ► 按模板生成六大核心部分                     │
├─────────────────────────────────────────────┤
│  Step 4: 输出与优化                          │
│  ► 输出 Markdown 文件，根据反馈调整          │
└─────────────────────────────────────────────┘
```

## Step 1: 收集项目信息

### 必须了解的信息

| 信息类别 | 需要收集的内容 |
|----------|----------------|
| **项目类型** | 前端/后端/全栈/移动端/桌面应用 |
| **主框架** | Vue/React/Angular/Node/Spring/Django 等 |
| **语言** | TypeScript/JavaScript/Java/Python/Go 等 |
| **架构模式** | 单体/微前端/微服务/Monorepo 等 |
| **包管理器** | npm/yarn/pnpm/maven/gradle 等 |

### 优化的流程：自动分析 → 信息提取 → 用户确认

#### 第一阶段：自动分析项目结构

**操作步骤：**

1. **扫描项目目录树**
   - 获取项目结构（仅显示关键文件和一级目录）
   - 忽略 node_modules、dist、build 等无关目录

2. **识别配置文件**
   - 检查是否存在以下文件：
     - `package.json` → npm/yarn/pnpm 项目
     - `tsconfig.json` → TypeScript 项目
     - `vite.config.ts/js` → Vite 构建
     - `webpack.config.js` → Webpack 构建
     - `babel.config.js` → Babel 配置
     - `.eslintrc.*` / `.prettierrc.*` → 代码规范
     - `docker-compose.yml` → Docker 配置
     - `pom.xml` / `requirements.txt` / `go.mod` → 后端项目
     - `.husky/` → Git hooks 配置

#### 第二阶段：自动提取项目信息

从已识别的配置文件中解析关键数据：

**从 `package.json` 提取：**
- 项目名称与描述
- 依赖框架及版本（Vue、React、Angular 等）
- 开发工具版本（TypeScript、Vite、Webpack 等）
- 包管理器类型
- 构建脚本命令

**从 `tsconfig.json` 提取：**
- 是否使用 TypeScript
- 编译目标与模块系统
- 路径别名配置

**从 `src/` 目录结构提取：**
- 项目是否为 Monorepo 结构
- 子包/工作区组织方式
- 主要业务模块划分

**从其他配置文件提取：**
- 构建工具与输出目标
- 代码质量工具（ESLint、Prettier 配置）
- Git 工作流方式
- 测试框架（如有 jest.config.js、vitest.config.ts）

#### 第三阶段：生成确认信息

基于自动提取的信息生成以下确认内容：

```
## 📋 项目信息确认

### 基本信息
- **项目名称**: [自动提取]
- **项目类型**: [前端/后端/全栈/其他 - 自动推断]
- **架构模式**: [单体/微前端/Monorepo/其他 - 自动识别]

### 技术栈
| 类别 | 技术 | 版本 |
|------|------|------|
| 主框架 | [Vue/React/Angular/Node...] | x.x.x |
| 编程语言 | [TypeScript/JavaScript/其他] | x.x.x |
| 构建工具 | [Vite/Webpack/其他] | x.x.x |
| 包管理器 | [pnpm/npm/yarn] | x.x.x |

### 开发规范工具
- ESLint: [已配置/未配置]
- Prettier: [已配置/未配置]
- Git Hooks: [已配置/未配置]
- 测试框架: [Jest/Vitest/其他/未配置]

### 项目结构
- 主源代码目录: src/
- 输出目录: [dist/build/其他]
- 主要子包/模块: [从 pnpm-workspace.yaml 或 src 目录自动识别]

---

**请确认以上信息是否准确。如信息有误，请说明需要修正的部分。**

**继续流程请回复：已确认，请继续**
```

#### 信息不完整的处理

如果自动分析无法确定某些关键信息，按优先级主动询问用户：

```
1. "我识别出这是一个 [项目类型] 项目。是否正确？"
2. "项目采用什么架构模式？（单体/微前端/Monorepo）"
3. "是否有其他特殊的技术栈需要说明？"
```

### 等待用户确认

- ⏳ 输出确认信息后，**等待用户明确回复**
- ✅ 仅当用户回复"**已确认，请继续**"（或类似确认指令）后，才能进入 Step 2
- ❌ 如用户指出错误，根据反馈修正后重新提交确认

## Step 2: 分析项目结构

### 前置条件

- ✅ 用户已回复"已确认，请继续"
- ✅ Step 1 已获得用户确认的项目基本信息

### 优化的流程：自动读取 → 深度解析 → 结构报告 → 用户确认

#### 第一阶段：自动读取关键配置文件

**操作步骤：**

系统自动查找并读取以下配置文件（按优先级）：

**包管理与依赖配置：**
```
package.json (最高优先级 - npm/yarn/pnpm)
pom.xml (Java/Maven 项目)
requirements.txt / Pipfile (Python 项目)
go.mod (Go 项目)
Cargo.toml (Rust 项目)
```

**构建与编译配置：**
```
vite.config.ts/js
webpack.config.js
babel.config.js
tsconfig.json
angular.json
nuxt.config.ts
next.config.js
```

**代码质量配置：**
```
.eslintrc.* / eslint.config.js
.prettierrc.* / .prettierrc
.stylelintrc.*
.editorconfig
```

**工程规范配置：**
```
.husky/ (Git hooks 配置)
commitlint.config.js (提交规范)
.gitignore
.npmignore
.dockerignore
docker-compose.yml
```

**工作区配置（Monorepo）：**
```
pnpm-workspace.yaml
lerna.json
workspaces (package.json 中)
nx.json
```

**测试框架配置：**
```
jest.config.js/ts
vitest.config.ts/js
cypress.config.js/ts
.mocharc.json
```

#### 第二阶段：深度解析配置内容

从已读取的配置文件中**智能提取**和**推断**关键信息：

**从 `package.json` 深度提取：**
- 所有依赖版本及其层级关系
- 依赖重复度分析（是否有重复依赖）
- 脚本命令完整列表
- 工作区子包列表（如果是 Monorepo）
- 项目入口文件 (main / module / exports)
- 导出规范（CJS / ESM / UMD）

**从 `tsconfig.json` 深度提取：**
- 编译目标 (target)
- 模块系统 (module)
- 完整的路径别名映射表
- 严格度配置 (strict / exactOptionalPropertyTypes 等)
- 装饰器与实验特性支持

**从 `vite.config.ts` / `webpack.config.js` 深度提取：**
- 入口点完整配置
- 输出目录与文件命名规则
- 别名映射验证（与 tsconfig 一致性检查）
- 环境变量前缀
- 构建优化配置（代码分割、压缩等）

**从 `src/` 目录结构推断：**
- 目录层级深度与规模
- 主要功能模块划分
- 是否遵循规范的目录结构（components/pages/utils 等）
- Monorepo 子包组织方式（packages/* / apps/*)
- 共享代码位置

**从 `package.json` scripts 推断项目特点：**
- 开发流程（dev / dev:app1 / dev:ui 等）
- 构建策略（build / build:app1 / build:lib 等）
- 测试框架与覆盖率工具
- 代码质量检查命令（lint / format / typecheck）
- 发布/部署流程（deploy / release 等）

**从工具配置推断规范制度：**
- Git Hook 工作流（pre-commit / commit-msg 等）
- 提交信息规范（conventional commits）
- ESLint 严格度级别
- Prettier 格式化配置（缩进、引号、换行等）

#### 第三阶段：生成项目结构详细报告

基于深度解析结果生成以下报告：

```
## 📊 项目结构深度分析报告

### 一、技术栈详细版本表
| 类别 | 技术名称 | 版本 | 用途说明 |
|------|----------|------|---------|
| 核心框架 | Vue/React/Angular | x.x.x | - |
| 编译工具 | TypeScript | x.x.x | - |
| 构建工具 | Vite/Webpack | x.x.x | - |
| 状态管理 | Pinia/Zustand | x.x.x | - |
| HTTP 客户端 | Axios/Fetch | x.x.x | - |
| [其他依赖] | ... | x.x.x | - |

### 二、构建与编译配置
- **入口点**: src/main.ts
- **输出目录**: dist/
- **模块格式**: ESM + CJS
- **别名配置**: @/ → src/ 等
- **环境变量前缀**: VITE_

### 三、项目结构分析
```
项目树形结构
├── src/
│   ├── components/   (共 X 个组件)
│   ├── pages/        (共 X 个页面)
│   ├── utils/        (工具函数)
│   ├── stores/       (状态管理 - Pinia)
│   ├── api/          (API 接口)
│   └── styles/       (样式文件)
├── packages/         (Monorepo 子包 - 共 X 个)
│   ├── @your-scope/ui
│   ├── @your-scope/utils
│   └── ...
└── [其他目录]
```

### 四、规范工具配置
- **代码检查**: ESLint (严格级别: 高/中/低)
- **代码格式**: Prettier (缩进: X 空格, 引号: 双/单)
- **Git Hooks**: Husky + commitlint
- **提交规范**: Conventional Commits
- **测试框架**: Jest/Vitest
- **代码覆盖**: [已配置/未配置]

### 五、开发脚本
| 命令 | 功能说明 | 执行时机 |
|------|---------|---------|
| pnpm dev | 启动本地开发服务 | 日常开发 |
| pnpm build | 生产构建 | 发版前 |
| pnpm lint | 代码检查 | pre-commit |
| pnpm test | 运行测试 | 提交前 |
| pnpm preview | 预览构建结果 | 构建后验证 |

### 六、工作区配置（如果是 Monorepo）
- **管理工具**: pnpm workspaces / Monorepo / Lerna
- **子包总数**: X 个
- **依赖共享**: [共享依赖版本统一度分析]
- **子包依赖关系图**: [包间依赖关系]

### 七、环境与部署
- **Docker 支持**: [已配置/未配置]
- **环境变量**: VITE_API_URL 等
- **部署脚本**: [部署命令列表]
- **CI/CD 配置**: [GitHub Actions/GitLab CI/其他]

---

### 潜在问题与建议
- ⚠️ [问题1]: 依赖版本不一致
- ⚠️ [问题2]: 目录结构不规范
- ✅ [建议1]: 建立统一的版本管理策略
- ✅ [建议2]: 优化 Monorepo 子包划分

---

**请确认以上分析是否准确、完整。如有遗漏或错误，请指出。**

**确认无误请回复：已确认，请进入 Step 3**
```

#### 信息完整性检查

自动检查以下事项：

```
□ 所有关键配置文件是否已读取
□ 依赖版本是否存在冲突或重复
□ 路径别名是否在 tsconfig 和构建工具间一致
□ 脚本命令是否完整可执行
□ 目录结构是否遵循规范
□ Monorepo 子包依赖关系是否清晰
□ 代码规范工具是否配置完整
```

**如果某项检查失败，则：**
1. 📌 在报告中标记为"⚠️ 未检测到"
2. ❓ 主动询问用户相关信息
3. 🔧 提供补充建议

### 等待用户确认

- ⏳ 输出结构报告后，**等待用户明确回复**
- ✅ 仅当用户回复"**已确认，请进入 Step 3**"（或类似确认指令）后，才能进入 Step 3
- ❌ 如用户指出错误或遗漏，**重新分析** → **更新报告** → **重新提交确认**

## Step 3: 生成规范文档

### 文档结构（六大核心部分）

详细模板见 [references/template.md](references/template.md)

```markdown
## 一、项目概览
├── 1.1 技术栈概览（含版本号）
├── 1.2 架构设计
└── 1.3 业务模块概述

## 二、代码组织
├── 2.1 目录结构与使用约束
├── 2.2 关键文件说明
├── 2.3 公共模块说明
├── 2.4 依赖关系管理
└── 2.5 核心流程

## 三、编码规范
├── 3.1 语言规范（TypeScript/Java/Python等）
├── 3.2 框架组件规范
├── 3.3 样式规范
├── 3.4 统一命名约定
└── 3.5 代码格式化规范

## 四、工程规范
├── 4.1 Git工作流与提交规范
├── 4.2 质量控制工具
└── 4.3 构建与发布

## 五、技术实践
├── 5.1 组件库使用规范
├── 5.2 页面搭建原则
├── 5.3 数据流与状态管理
├── 5.4 性能优化策略
├── 5.5 异常处理机制
└── 5.6 特性处理（国际化、访问性等）

## 六、开发指南
├── 6.1 本地开发指南
└── 6.2 特殊开发模式说明
```

### 生成原则

1. **具体而非泛泛** - 包含实际版本号、真实目录结构、具体命令
2. **可执行性** - 每条规范都应可直接遵循
3. **项目针对性** - 根据项目特点调整内容，删除不适用部分
4. **示例驱动** - 提供代码示例说明规范

## Step 4: 输出与优化

### 输出位置

默认输出到项目根目录：`.workspace/project_rules.md`

### 格式要求

- 使用一级标题序号（如"一、"）
- 使用多级数字序号（如"1.1"、"2.1.1"）
- 目录结构使用 ``` 代码块
- 命令使用 `bash` 代码块
- 配置示例使用对应语言标记

### 根据反馈调整

生成后询问用户：
- "是否需要补充某个部分的详细内容？"
- "是否有项目特有的规范需要添加？"

## 常见项目类型速查

### Vue 3 + TypeScript 项目

重点关注：
- Composition API vs Options API 规范
- Pinia 状态管理规范
- Vue Router 路由组织
- Vite 构建配置

### React + TypeScript 项目

重点关注：
- 函数组件 vs Class 组件规范
- Hooks 使用规范
- Redux/Zustand 状态管理
- Next.js/CRA 特定配置

### Node.js 后端项目

重点关注：
- Express/Koa/NestJS 框架规范
- API 设计规范（RESTful/GraphQL）
- 数据库访问规范
- 错误处理与日志规范

### Monorepo 项目

额外关注：
- 工作区配置（pnpm-workspace/lerna）
- 包间依赖管理
- 统一构建与发布流程
- 共享代码组织

## 输出示例

完整示例见 [references/template.md](references/template.md)

```markdown
# [项目名称] 项目架构与代码规范

## 一、项目概览

### 1.1 技术栈概览

| 类别 | 技术 | 版本 |
|------|------|------|
| 基础框架 | Vue | 3.4.x |
| 构建工具 | Vite | 5.x |
| 类型系统 | TypeScript | 5.3.x |
| 状态管理 | Pinia | 2.1.x |
| 路由 | Vue Router | 4.2.x |
| UI 组件库 | Element Plus | 2.5.x |
| HTTP 请求 | Axios | 1.6.x |
| 包管理器 | pnpm | 8.x |

### 1.2 架构设计

本项目采用**单体应用**架构，基于 Vue 3 Composition API...
```