# 项目规范文档模板

> 本模板用于生成项目架构与代码规范文档，根据实际项目类型调整内容。

---

# [项目名称] 项目架构与代码规范

## 一、项目概览

### 1.1 技术栈概览

| 类别 | 技术 | 版本 | 说明 |
|------|------|------|------|
| 基础框架 | [框架名] | x.x.x | |
| 构建工具 | [工具名] | x.x.x | |
| 路由系统 | [路由库] | x.x.x | |
| 状态管理 | [状态库] | x.x.x | |
| 包管理器 | [管理器] | x.x.x | |
| Node 版本 | Node.js | >=x.x.x | |
| UI 组件库 | [组件库] | x.x.x | |
| HTTP 请求 | [请求库] | x.x.x | |
| 国际化 | [i18n库] | x.x.x | |
| 类型系统 | TypeScript | x.x.x | |
| 代码检查 | ESLint | x.x.x | |
| 格式化 | Prettier | x.x.x | |
| 样式检查 | StyleLint | x.x.x | |
| 提交规范 | commitlint | x.x.x | |

### 1.2 架构设计

#### 整体架构

[描述项目架构模式：单体应用/微前端/微服务/SSR等]

```
┌─────────────────────────────────────────────────┐
│                   [架构图]                       │
│                                                 │
│  [根据项目绘制模块关系图]                         │
│                                                 │
└─────────────────────────────────────────────────┘
```

#### 核心架构原则

1. **[原则1]** - [说明]
2. **[原则2]** - [说明]
3. **[原则3]** - [说明]

#### 特殊架构说明（如微前端）

如适用，补充以下内容：
- **集成方式**: [qiankun/single-spa/Module Federation等]
- **应用间通信**: [通信机制]
- **生命周期管理**: [管理方式]
- **公共依赖处理**: [处理方式]

### 1.3 业务模块概述

| 模块名称 | 路径 | 主要职责 | 依赖模块 |
|----------|------|----------|----------|
| [模块1] | `src/modules/xxx` | [职责描述] | - |
| [模块2] | `src/modules/yyy` | [职责描述] | 模块1 |

---

## 二、代码组织

### 2.1 目录结构与使用约束

#### 2.1.1 主要源码目录

```
src/
├── api/                    # API 请求封装
│   ├── modules/           # 按模块划分的 API
│   └── index.ts           # API 统一导出
├── assets/                 # 静态资源
│   ├── images/            # 图片资源
│   ├── fonts/             # 字体文件
│   └── styles/            # 全局样式
├── components/             # 公共组件
│   ├── base/              # 基础组件
│   └── business/          # 业务组件
├── composables/            # 组合式函数 (Vue) / Hooks (React)
├── constants/              # 常量定义
├── directives/             # 自定义指令 (Vue)
├── layouts/                # 布局组件
├── locales/                # 国际化资源
│   ├── zh-CN/             # 中文
│   └── en-US/             # 英文
├── plugins/                # 插件配置
├── router/                 # 路由配置
│   ├── modules/           # 路由模块
│   └── index.ts           # 路由入口
├── stores/                 # 状态管理
│   ├── modules/           # Store 模块
│   └── index.ts           # Store 入口
├── types/                  # 类型定义
│   ├── api/               # API 相关类型
│   ├── components/        # 组件类型
│   └── global.d.ts        # 全局类型
├── utils/                  # 工具函数
├── views/                  # 页面组件
│   └── [module]/          # 按模块组织
│       ├── components/    # 页面私有组件
│       ├── hooks/         # 页面私有 hooks
│       └── index.vue      # 页面入口
├── App.vue                 # 根组件
└── main.ts                 # 应用入口
```

#### 2.1.2 根目录关键文件

```
project-root/
├── .husky/                 # Git hooks 配置
├── .vscode/                # VSCode 配置
├── public/                 # 公共静态资源
├── .env                    # 环境变量（基础）
├── .env.development        # 开发环境变量
├── .env.production         # 生产环境变量
├── .eslintrc.cjs           # ESLint 配置
├── .prettierrc             # Prettier 配置
├── .stylelintrc.cjs        # StyleLint 配置
├── commitlint.config.cjs   # 提交规范配置
├── index.html              # HTML 入口
├── package.json            # 项目配置
├── tsconfig.json           # TypeScript 配置
├── vite.config.ts          # 构建配置
└── README.md               # 项目说明
```

#### 2.1.3 目录使用约束

| 文件类型 | 存放位置 | 命名规则 | 示例 |
|----------|----------|----------|------|
| 页面文件 | `src/views/[module]/` | PascalCase | `UserList.vue` |
| 公共组件 | `src/components/` | PascalCase | `BaseButton.vue` |
| 页面私有组件 | `src/views/[module]/components/` | PascalCase | `UserCard.vue` |
| API 请求 | `src/api/modules/` | camelCase | `user.ts` |
| 类型定义 | `src/types/` | PascalCase | `User.ts` |
| Store 模块 | `src/stores/modules/` | camelCase | `user.ts` |
| 样式文件 | 组件同级或 `src/assets/styles/` | kebab-case | `user-list.scss` |
| 工具函数 | `src/utils/` | camelCase | `formatDate.ts` |
| 多语言 | `src/locales/[lang]/` | camelCase | `common.json` |

### 2.2 关键文件说明

#### 配置文件

| 文件 | 用途 | 关键配置 |
|------|------|----------|
| `tsconfig.json` | TypeScript 编译配置 | paths 别名、strict 模式 |
| `vite.config.ts` | 构建工具配置 | 代理、别名、插件 |
| `.env.*` | 环境变量 | API 地址、功能开关 |

#### 代码质量配置

| 文件 | 用途 |
|------|------|
| `.eslintrc.cjs` | 代码规则检查 |
| `.prettierrc` | 代码格式化 |
| `.stylelintrc.cjs` | 样式规则检查 |
| `commitlint.config.cjs` | 提交信息规范 |

### 2.3 公共模块说明

[如有 Git submodule、共享包等，在此说明]

### 2.4 依赖关系管理

#### 外部依赖

| 服务/系统 | 用途 | 配置位置 |
|-----------|------|----------|
| [服务名] | [用途] | `.env` |

#### 关键第三方库约束

| 库名 | 使用约束 |
|------|----------|
| axios | 统一通过 `src/api` 调用，禁止直接 import |
| lodash-es | 按需引入，禁止整包导入 |

### 2.5 核心流程

#### 路由处理流程

```
用户访问 URL
    ↓
路由守卫（权限检查）
    ↓
加载页面组件（懒加载）
    ↓
页面渲染
```

#### API 调用流程

```
组件调用 API 方法
    ↓
请求拦截器（添加 token、处理参数）
    ↓
发送请求
    ↓
响应拦截器（错误处理、数据转换）
    ↓
返回数据给组件
```

---

## 三、编码规范

### 3.1 TypeScript 规范

#### 类型定义规则

```typescript
// ✅ 推荐：使用 interface 定义对象类型
interface User {
  id: number;
  name: string;
  email?: string;  // 可选属性
}

// ✅ 推荐：使用 type 定义联合类型、交叉类型
type Status = 'pending' | 'active' | 'inactive';
type UserWithRole = User & { role: string };

// ❌ 避免：使用 any
const data: any = fetchData();

// ✅ 推荐：使用 unknown 替代 any
const data: unknown = fetchData();
if (typeof data === 'string') {
  // 类型收窄后使用
}
```

#### 函数类型规则

```typescript
// ✅ 推荐：明确参数和返回值类型
function formatDate(date: Date, format: string): string {
  // ...
}

// ✅ 推荐：使用泛型增强复用性
function getItem<T>(list: T[], index: number): T | undefined {
  return list[index];
}
```

#### 类型导出规范

```typescript
// types/user.ts
export interface User {
  id: number;
  name: string;
}

export type UserStatus = 'active' | 'inactive';

// 使用时
import type { User, UserStatus } from '@/types/user';
```

### 3.2 组件规范

#### Vue 3 Composition API 规范

```vue
<script setup lang="ts">
// 1. 类型导入
import type { User } from '@/types';

// 2. 组件导入
import BaseButton from '@/components/BaseButton.vue';

// 3. Props 定义
interface Props {
  user: User;
  loading?: boolean;
}
const props = withDefaults(defineProps<Props>(), {
  loading: false,
});

// 4. Emits 定义
interface Emits {
  (e: 'update', user: User): void;
  (e: 'delete', id: number): void;
}
const emit = defineEmits<Emits>();

// 5. 响应式状态
const count = ref(0);
const userInfo = reactive<User>({ id: 0, name: '' });

// 6. 计算属性
const fullName = computed(() => `${userInfo.name}`);

// 7. 方法
function handleClick() {
  emit('update', userInfo);
}

// 8. 生命周期
onMounted(() => {
  // 初始化逻辑
});

// 9. 侦听器
watch(() => props.user, (newVal) => {
  // 处理变化
});
</script>

<template>
  <div class="user-card">
    <!-- 模板内容 -->
  </div>
</template>

<style lang="scss" scoped>
.user-card {
  // 样式
}
</style>
```

#### React 函数组件规范

```tsx
// 1. 类型定义
interface UserCardProps {
  user: User;
  loading?: boolean;
  onUpdate: (user: User) => void;
}

// 2. 组件定义
export const UserCard: React.FC<UserCardProps> = ({
  user,
  loading = false,
  onUpdate,
}) => {
  // 3. State
  const [count, setCount] = useState(0);

  // 4. Derived state
  const fullName = useMemo(() => user.name, [user]);

  // 5. Effects
  useEffect(() => {
    // 副作用
  }, [user]);

  // 6. Handlers
  const handleClick = useCallback(() => {
    onUpdate(user);
  }, [user, onUpdate]);

  // 7. Render
  return (
    <div className="user-card">
      {/* JSX 内容 */}
    </div>
  );
};
```

### 3.3 样式规范

#### 预处理器

使用 SCSS/Less，启用 scoped 样式隔离。

#### BEM 命名规范

```scss
// Block（块）: 独立的功能组件
.user-card { }

// Element（元素）: 块的组成部分，用双下划线连接
.user-card__header { }
.user-card__body { }
.user-card__footer { }

// Modifier（修饰符）: 状态或变体，用双连字符连接
.user-card--active { }
.user-card--disabled { }
.user-card__header--large { }
```

#### CSS 变量管理

```scss
// variables.scss
:root {
  // 颜色
  --color-primary: #409eff;
  --color-success: #67c23a;
  --color-warning: #e6a23c;
  --color-danger: #f56c6c;

  // 字体
  --font-size-sm: 12px;
  --font-size-base: 14px;
  --font-size-lg: 16px;

  // 间距
  --spacing-xs: 4px;
  --spacing-sm: 8px;
  --spacing-md: 16px;
  --spacing-lg: 24px;
}
```

### 3.4 统一命名约定

| 类型 | 规则 | 示例 |
|------|------|------|
| **文件名 - 组件** | PascalCase | `UserCard.vue` |
| **文件名 - 工具/API** | camelCase | `formatDate.ts` |
| **文件名 - 样式** | kebab-case | `user-card.scss` |
| **变量** | camelCase | `userName` |
| **常量** | UPPER_SNAKE_CASE | `MAX_COUNT` |
| **类名** | PascalCase | `UserService` |
| **接口名** | PascalCase + I前缀(可选) | `User` 或 `IUser` |
| **类型别名** | PascalCase | `UserStatus` |
| **枚举** | PascalCase | `StatusEnum` |
| **CSS 类名** | kebab-case (BEM) | `user-card__header` |

### 3.5 代码格式化规范

```json
// .prettierrc
{
  "printWidth": 100,
  "tabWidth": 2,
  "useTabs": false,
  "semi": true,
  "singleQuote": true,
  "trailingComma": "es5",
  "bracketSpacing": true,
  "arrowParens": "always",
  "endOfLine": "lf"
}
```

---

## 四、工程规范

### 4.1 Git 工作流与提交规范

#### 分支策略

| 分支 | 用途 | 命名规则 |
|------|------|----------|
| `main` | 生产环境代码 | - |
| `develop` | 开发主分支 | - |
| `feature/*` | 功能开发 | `feature/user-login` |
| `bugfix/*` | Bug 修复 | `bugfix/login-error` |
| `hotfix/*` | 紧急修复 | `hotfix/security-fix` |
| `release/*` | 发布准备 | `release/v1.2.0` |

#### 提交信息规范

```
<type>(<scope>): <subject>

<body>

<footer>
```

**Type 类型：**

| Type | 说明 |
|------|------|
| `feat` | 新功能 |
| `fix` | Bug 修复 |
| `docs` | 文档更新 |
| `style` | 代码格式（不影响功能） |
| `refactor` | 重构 |
| `perf` | 性能优化 |
| `test` | 测试相关 |
| `chore` | 构建/工具变动 |

**示例：**

```
feat(user): 添加用户登录功能

- 实现登录表单组件
- 添加登录 API 调用
- 处理登录状态存储

Closes #123
```

### 4.2 质量控制工具

#### 代码检查流程

```bash
# 提交前自动执行
pnpm lint          # ESLint 检查
pnpm lint:style    # StyleLint 检查
pnpm type-check    # TypeScript 类型检查
```

#### Husky + lint-staged 配置

```json
// package.json
{
  "lint-staged": {
    "*.{js,ts,vue}": ["eslint --fix"],
    "*.{css,scss,vue}": ["stylelint --fix"],
    "*.{json,md}": ["prettier --write"]
  }
}
```

### 4.3 构建与发布

#### 环境区分

| 环境 | 配置文件 | API 地址 |
|------|----------|----------|
| 开发 | `.env.development` | `http://localhost:3000` |
| 测试 | `.env.staging` | `https://api-staging.xxx.com` |
| 生产 | `.env.production` | `https://api.xxx.com` |

#### 常用脚本

```bash
pnpm dev           # 启动开发服务器
pnpm build         # 生产构建
pnpm build:staging # 测试环境构建
pnpm preview       # 预览构建结果
pnpm lint          # 代码检查
pnpm test          # 运行测试
```

---

## 五、技术实践

### 5.1 组件库使用规范

#### 按需引入

```typescript
// ✅ 推荐：按需引入
import { ElButton, ElInput } from 'element-plus';

// ❌ 避免：全量引入
import ElementPlus from 'element-plus';
```

#### 组件封装原则

1. **单一职责** - 每个组件只做一件事
2. **Props 明确** - 类型完整、默认值合理
3. **事件命名** - 使用 `on` 前缀或动词
4. **Slot 灵活** - 提供默认内容和具名插槽

### 5.2 页面搭建原则

#### 标准页面结构

```vue
<template>
  <div class="page-container">
    <!-- 页面头部 -->
    <header class="page-header">
      <h1>页面标题</h1>
      <div class="page-actions">
        <!-- 操作按钮 -->
      </div>
    </header>

    <!-- 搜索/筛选区 -->
    <section class="page-filter">
      <!-- 筛选表单 -->
    </section>

    <!-- 主内容区 -->
    <main class="page-content">
      <!-- 列表/表格/详情 -->
    </main>

    <!-- 分页 -->
    <footer class="page-footer">
      <!-- 分页组件 -->
    </footer>
  </div>
</template>
```

### 5.3 数据流与状态管理

#### Store 模块结构

```typescript
// stores/modules/user.ts
import { defineStore } from 'pinia';

interface UserState {
  userInfo: User | null;
  token: string;
}

export const useUserStore = defineStore('user', {
  state: (): UserState => ({
    userInfo: null,
    token: '',
  }),

  getters: {
    isLoggedIn: (state) => !!state.token,
  },

  actions: {
    async login(credentials: LoginParams) {
      const { token, user } = await loginApi(credentials);
      this.token = token;
      this.userInfo = user;
    },

    logout() {
      this.token = '';
      this.userInfo = null;
    },
  },

  persist: {
    key: 'user',
    paths: ['token'],
  },
});
```

### 5.4 性能优化策略

| 策略 | 实现方式 |
|------|----------|
| 路由懒加载 | `() => import('@/views/xxx.vue')` |
| 组件懒加载 | `defineAsyncComponent()` |
| 图片懒加载 | `v-lazy` 指令或 Intersection Observer |
| 虚拟滚动 | 长列表使用虚拟滚动组件 |
| 防抖节流 | 搜索输入、滚动事件处理 |
| 缓存 | `<keep-alive>` 缓存页面状态 |

### 5.5 异常处理机制

#### 全局错误处理

```typescript
// 前端错误捕获
app.config.errorHandler = (err, vm, info) => {
  console.error('Global error:', err);
  // 上报错误
};

// API 错误处理
axios.interceptors.response.use(
  (response) => response,
  (error) => {
    const { status, data } = error.response || {};
    
    switch (status) {
      case 401:
        // 跳转登录
        break;
      case 403:
        // 无权限提示
        break;
      case 500:
        // 服务器错误提示
        break;
    }
    
    return Promise.reject(error);
  }
);
```

### 5.6 国际化处理

```typescript
// locales/zh-CN/common.json
{
  "button": {
    "submit": "提交",
    "cancel": "取消",
    "confirm": "确认"
  }
}

// 使用
import { useI18n } from 'vue-i18n';
const { t } = useI18n();
// t('button.submit') => "提交"
```

---

## 六、开发指南

### 6.1 本地开发指南

#### 环境准备

```bash
# 1. 确认 Node 版本
node -v  # >= 18.x

# 2. 安装 pnpm
npm install -g pnpm

# 3. 克隆项目
git clone [repository-url]
cd [project-name]

# 4. 安装依赖
pnpm install

# 5. 配置环境变量
cp .env.example .env.development

# 6. 启动开发服务器
pnpm dev
```

#### 常用命令

| 命令 | 说明 |
|------|------|
| `pnpm dev` | 启动开发服务器 |
| `pnpm build` | 生产环境构建 |
| `pnpm lint` | 代码检查 |
| `pnpm lint:fix` | 代码检查并自动修复 |
| `pnpm type-check` | TypeScript 类型检查 |
| `pnpm test` | 运行测试 |
| `pnpm preview` | 预览构建结果 |

### 6.2 开发注意事项

1. **提交前检查** - 确保 lint 和 type-check 通过
2. **及时更新依赖** - 定期更新依赖，关注安全漏洞
3. **代码审查** - 所有代码通过 PR 合并，至少一人审核
4. **文档同步** - 接口变更时同步更新类型定义

---

> 📝 本文档由 project-rules skill 生成，根据项目实际情况进行调整。
