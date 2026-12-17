# 设计文档

## 文档信息

- **需求名称**: [填写需求名称]
- **设计日期**: [YYYY-MM-DD]
- **所属子包**: [如适用,填写子包名称]
- **关联需求文档**: [需求文档路径]

---

## 1. 设计概述

### 1.1 设计目标
> 简述本次设计要达成的目标

[填写设计目标]

### 1.2 设计稿信息概览

**设计稿基本信息** (从需求文档获取):
- file_id: [设计稿文件ID]
- layer_id: [主图层ID]
- 设计稿链接: [如有]

**子图层列表** (如适用):
| 子图层名称 | Layer ID | 关联功能模块 | 说明 |
|-----------|----------|-------------|------|
| [图层1] | [layer_id_1] | [对应的页面/组件] | [说明] |
| [图层2] | [layer_id_2] | [对应的页面/组件] | [说明] |

> 注意：如果需求文档中提供了设计稿信息，请在此处记录，便于后续开发时关联设计稿查看详细设计

### 1.3 设计原则
- [ ] 组件复用优先（优先级：@your-scope/ui-vue3 > your-design-system > 自定义组件）
- [ ] 工具函数优先使用 @your-scope/util（避免重复造轮子）
- [ ] 符合项目规范（遵循项目命名、目录结构等规范）
- [ ] 性能优先（代码分割、懒加载、虚拟滚动等）
- [ ] 可维护性优先（清晰的代码结构和注释）
- [ ] 安全性优先（XSS防护、权限控制等）
- [ ] 类型安全（完整的 TypeScript 类型定义）

---

## 2. 架构设计

### 2.1 模块划分

#### 模块 1: [模块名称]

**职责**: [模块职责说明]

**依赖关系**:
- 依赖模块: [列出依赖的模块]
- 被依赖模块: [列出被依赖的模块]

### 2.2 数据流设计

```
用户操作 → View 层 → Action 触发 (handle 开头) 
→ API 调用 (save/update/delete/validate/fetch) 
→ State 更新 (Pinia) → View 更新
```

---

## 3. UI 组件库使用规范

### 3.1 组件选择优先级

**⭐ 重要：严格遵循以下优先级顺序**

```
优先级： @your-scope/ui-vue3 > your-design-system > 自定义组件
```

#### 第一优先级：@your-scope/ui-vue3
- **组件前缀**: `bl-`（如 `bl-select`、`bl-table`、`bl-form`）
- **说明**: 金融系统业务组件库（54+ 业务组件）
- **文档**: 参考 ui-components skill 或 references/ 文件夹

#### 第二优先级：your-design-system
- **组件前缀**: `md-`（如 `md-button`、`md-input`、`md-dialog`）
- **说明**: 基于 element-plus 源码改造，用法与 element-plus 一致
- **文档**: 参考 element-plus 官方文档

#### 第三优先级：自定义组件
- **说明**: 仅在前两个组件库都无法满足需求时才自定义开发
- **要求**: 必须充分复用，放在 `components/base-com/` 目录

### 3.2 组件自动导入

项目已配置 unplugin-vue-components，无需手动导入组件

---

## 4. 页面设计

### 4.1 页面列表

| 页面名称 | 路由路径 | 文件名 | 功能说明 | 权限要求 |
|---------|---------|--------|---------|---------|
| [页面1] | /path1 | path1.vue | [功能说明] | [权限] |

> 注意：页面文件使用 kebab-case 命名（如 `domain-list.vue`）

### 4.2 页面详情

#### 页面 1: [页面名称]

**文件路径**: `src/pages/[模块名]/[页面名].vue`

**设计稿信息**: 
- file_id: [从需求文档中获取]
- layer_id: [从需求文档中获取]
- 设计稿说明: [如有特殊说明]

**页面组件示例**:
```vue
<template>
  <div class="page-container">
    <!-- 使用 kebab-case 命名 -->
    <header-component />
    <main-content />
  </div>
</template>

<script setup lang="ts">
// 导入时使用 PascalCase
import HeaderComponent from '@/components/base-com/base-header.vue';

// 类型定义（接口以 I 开头，类型以 T 开头）
interface IPageState {
  loading: boolean;
  data: TDataType[];
}

type TDataType = { id: string; name: string };

// 国际化使用（useI18n 已自动导入）
const { t } = useI18n();

// 弹窗使用（使用 useCreateDialog，不要使用 useDialog）
const { showDialog } = useCreateDialog();

async function handleOpenDialog() {
  await showDialog(UserDetailDialog, {
    title: '用户详情',
    userId: '123'
  });
}
</script>

<style scoped lang="scss">
@import '@/styles/variables.scss';
@import '@/styles/mixins.scss';

.page-container {
  padding: $spacing-md;
  @include flex-center;
}
</style>
```

---

## 5. 组件设计

### 5.1 组件树结构

```
src/
├── components/              # 全局组件
│   ├── base-com/           # 基础组件（base- 开头）
│   └── svg-icon/           # SVG 图标组件
├── pages/                  # 页面目录（kebab-case 命名）
│   └── [模块名]/
│       ├── list.vue       # 列表页
│       ├── detail.vue     # 详情页（新增/编辑/查看）
│       └── components/    # 模块私有组件
```

### 5.2 组件命名规范

- **文件命名**: kebab-case（如 `user-detail.vue`）
- **模板中使用**: kebab-case（如 `<user-detail />`）
- **导入时使用**: PascalCase（如 `import UserDetail from './user-detail.vue'`）
- **基础组件**: 以 `base` 开头（如 `base-button.vue`）
- **列表页面**: 以 `xxx-list` 命名（如 `user-list.vue`）
- **详情页面**: 以 `xxx-detail` 命名（如 `user-detail.vue`）

### 5.3 组件详情

#### 组件 1: [组件名称]

**组件用途**: [组件的作用和使用场景]

**设计稿信息** (如适用):
- file_id: [从需求文档中获取]
- layer_id: [从需求文档中获取]
- 对应子图层: [如果组件对应特定子图层]

**组件类型**: 
- [ ] 业务组件（放在模块 components/ 目录）
- [ ] 基础组件（放在 src/components/base-com/ 目录）
- [ ] 布局组件（放在 src/layouts/ 目录）

**组件定义**:
```typescript
// Props 使用 kebab-case 命名
interface IComponentProps {
  userName: string;        // 使用时：user-name
  maxCount?: number;       // 使用时：max-count
}

// 事件处理方法以 handle 开头
interface IComponentEmits {
  (e: 'change', value: string): void;
  (e: 'submit', data: IFormData): void;
}
```

**组件实现要点**:
- vue、ref、computed 等已自动导入
- Props/Emits 使用 TypeScript 接口定义
- 事件处理方法以 handle 开头
- 使用 BEM 命名规范
- 优先使用项目样式变量和 Mixin

---

## 6. 状态管理设计

### 6.1 Store 设计

#### Store 1: [Store 名称]

```typescript
// stores/moduleStore.ts
// pinia 和 defineStore 已自动导入
export const useModuleStore = defineStore('module', {
  state: (): IModuleState => ({
    data: [] as TDataType[],
    loading: false,
    error: null as Error | null
  }),

  getters: {
    dataCount: (state): number => state.data.length
  },

  actions: {
    // 查询方法以 fetch 开头
    async fetchData() {
      this.loading = true;
      try {
        this.data = await api.fetchData();
      } finally {
        this.loading = false;
      }
    },
    
    // 重置状态
    resetState() {
      this.$reset();
    }
  }
});

// 类型定义（接口以 I 开头，类型以 T 开头）
interface IModuleState {
  data: TDataType[];
  loading: boolean;
  error: Error | null;
}

type TDataType = { id: string; name: string };
```

### 6.2 状态共享策略

```
全局状态 (Global State)
├── 用户信息 (User Store)
├── 权限信息 (Permission Store)
└── 应用配置 (Config Store)

模块状态 (Module State)
└── 各功能模块 Store

组件状态 (Component State)
└── 使用 ref/reactive 管理
```

---

## 7. 接口设计

### 7.1 API 目录结构

```
api/
├── [模块名称]/    # 业务接口模块
│   └── index.ts    # 统一导出入口
├── service/    # http请求实例模块
└── common/     # 通用接口
```

### 7.2 接口命名规范

**必须遵循以下命名规范：**
- **新增**: `save` 开头（如 `saveUser`）
- **更新**: `update` 开头（如 `updateUser`）
- **删除**: `delete` 开头（如 `deleteUser`）
- **校验**: `validate` 开头（如 `validateUser`）
- **查询**: `fetch` 开头（如 `fetchUserList`）

### 7.3 接口详情

#### 接口模块 1: [模块名称]

```typescript
// api/service/module.ts
// Http 已通过自动导入引入（来自 @your-scope/util）

import contractReviewHttp from '@/api/service/contractReviewHttp';
import { getPlatform } from '@/utils';

/**
 * 待审查合同删除 - 请求参数
 */
export interface IDeleteParams {
    businessNo: string; // 业务编号
}

/**
 * 待审查合同删除 - 响应数据
 */
export interface IDeleteData {
    code?: string; // 响应代码
    msg?: string; // 响应消息
    tid?: string; // 事务ID
}

/**
 * 待审查合同删除接口
 */
export function deleteContract(
    params: IDeleteParams
): Promise<Ajax.BaseResponse<IDeleteData>> {
    return contractReviewHttp.post<IDeleteParams, IDeleteData>({
        url: `/${getPlatform()}/contract-review/delete`,
        params,
        isShowLoading: true,
    });
}
```

---

## 8. 类型定义设计

### 8.1 类型文件组织

**按业务模块划分**

```
typings/
├── common/              # 通用类型（分页、响应、表单状态等）
│   └── index.ts
├── user-management/     # 用户管理模块类型
│   └── index.ts
└── [业务模块名]/        # 其他业务模块类型
    └── index.ts
```

### 8.2 类型命名规范

**⭐ 重要：严格遵循以下命名规范**

- **接口定义**: 以 `I` 开头（如 `IUserInfo`）
- **类型别名**: 以 `T` 开头（如 `TUserStatus`）
- **枚举类型**: 以 `Enum` 结尾（如 `StatusEnum`）
- **常量**: 使用大写下划线（如 `USER_NAME`、`MAX_COUNT`）

### 8.3 数据模型设计规范

**⭐ 关键规则：页面数据模型的 key 必须与后端接口返回的 key 保持一致**

**设计原则**：
- ✅ **直接使用**后端返回的字段名，避免额外的数据转换
- ✅ **保持一致性**，前后端使用相同的命名约定
- ✅ **TypeScript 类型定义**要完全对应后端接口文档
- ⚠️ **仅在必要时**才进行字段映射（如命名冲突、业务需求）

**示例对比**：

```typescript
// ❌ 错误示例：自定义字段名，需要额外转换
interface IUserInfo {
  id: string;
  fullName: string;      // 后端返回 userName
  phoneNumber: string;   // 后端返回 phone
  emailAddress: string;  // 后端返回 email
}

// 需要手动转换（增加复杂度和出错风险）
const userData = {
  id: res.id,
  fullName: res.userName,
  phoneNumber: res.phone,
  emailAddress: res.email
};

// ✅ 正确示例：直接使用后端字段名
interface IUserInfo {
  id: string;
  userName: string;   // 与后端一致
  phone: string;      // 与后端一致
  email: string;      // 与后端一致
}

// 无需转换，直接使用
const userData: IUserInfo = res;
```

**特殊情况处理**：

如果确实需要进行字段映射（如后端字段名不符合前端规范），应该：
1. 在设计文档中明确说明映射原因
2. 使用工具函数统一处理映射逻辑
3. 添加清晰的注释说明映射关系

### 8.4 核心类型定义

```typescript
// typings/common/index.ts

// 分页参数（接口以 I 开头）
export interface IPaginationParams {
  page: number;
  pageSize: number;
}

// 分页响应
export interface IPaginationResponse<T> {
  list: T[];
  total: number;
}

// 通用响应
export interface IApiResponse<T = any> {
  code: number;
  message: string;
  data: T;
}

// 表单状态（类型别名以 T 开头）
export type TFormStatus = 'idle' | 'loading' | 'success' | 'error';

// 枚举类型以 Enum 结尾
export enum ActionTypeEnum {
  CREATE = 'create',
  UPDATE = 'update',
  DELETE = 'delete',
  VIEW = 'view'
}
```

**模块类型示例**：

```typescript
// typings/user-management/index.ts

// ⭐ 注意：接口字段名必须与后端返回的字段名保持一致
// 接口定义（I 开头）
export interface IUserInfo {
  id: string;
  name: string;          // 如果后端返回 name，则使用 name
  status: TUserStatus;
}

// 类型别名（T 开头）
export type TUserStatus = 'active' | 'inactive' | 'locked';

// 枚举（Enum 结尾）
export enum UserStatusEnum {
  ACTIVE = 'active',
  INACTIVE = 'inactive',
  LOCKED = 'locked'
}
```

---

## 9. 工具函数设计

### 9.1 工具函数优先级

**⭐ 重要：严格遵循以下优先级顺序**

```
优先级： @your-scope/util > 自定义工具函数
```

#### 第一优先级：@your-scope/util

```typescript
// @your-scope/util 已自动导入，包含 72+ 个工具函数：
// - 网络请求：Http
// - 数据处理：deepClone, deepMerge, omit, pick
// - 时间格式化：formatDate, parseDate
// - 存储：Storage
// - 防抖节流：debounce, throttle
// - 金额计算：add, subtract, multiply, divide
// - 类型判断：isArray, isObject, isString, isNumber
// - 文件操作：downloadFile, uploadFile
// 更多功能请参考 common-utils skill
```

#### 第二优先级：自定义工具函数

**仅在 @your-scope/util 不满足需求时才自定义**

### 9.2 自定义工具函数示例

```typescript
// utils/validate.ts
export function validatePhone(phone: string): boolean {
  return /^1[3-9]\d{9}$/.test(phone);
}

export function validateEmail(email: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);
}
```

---

## 10. 国际化设计

### 10.1 国际化规范

**语言包路径**: `src/locales/lang`

**Key 命名规则**: 
- ⭐ 使用完整中文文案作为 key（不使用命名空间式 key）
- ✅ 正确：`t('请选择满意的原因')`
- ❌ 错误：`t('common.pleaseSelect')`

**新增前必须检查**: 避免重复添加相同的翻译

### 10.2 语言包示例

```typescript
// locales/lang/zh-CN.ts
export default {
  '请选择满意的原因': '请选择满意的原因',
  '提交': '提交',
  '取消': '取消',
  '保存成功': '保存成功',
};

// locales/lang/en.ts
export default {
  '请选择满意的原因': 'Please select the reason for satisfaction',
  '提交': 'Submit',
  '取消': 'Cancel',
  '保存成功': 'Saved successfully',
};
```

### 10.3 使用方式

```vue
<template>
  <div>{{ t('请选择满意的原因') }}</div>
  <md-button>{{ t('提交') }}</md-button>
</template>

<script setup lang="ts">
// useI18n 已自动导入
const { t } = useI18n();

function handleSubmit() {
  ElMessage.success(t('保存成功'));
}
</script>
```

---

## 11. 性能优化设计

### 11.1 代码层面优化

- **组件懒加载**: 使用 `() => import()` 异步导入
- **路由懒加载**: 路由组件使用动态导入
- **计算属性缓存**: 合理使用 `computed`
- **避免不必要的响应式**: 使用 `shallowRef`、`shallowReactive`
- **虚拟滚动**: 长列表使用虚拟滚动组件

### 11.2 资源加载优化

- **图片懒加载**: 使用 `v-lazy` 指令
- **代码分割**: 使用 Vite 的代码分割功能
- **CDN 加速**: 静态资源使用 CDN
- **Gzip 压缩**: 开启服务器 Gzip 压缩

### 11.3 请求优化

- **请求防抖节流**: 优先使用 @your-scope/util 提供的 `debounce`、`throttle`
- **请求取消**: 使用 `AbortController` 取消重复请求
- **数据缓存**: 合理使用缓存策略
- **接口并发**: 多个独立接口使用 `Promise.all`

---

## 12. 错误处理设计

### 12.1 接口错误处理

```typescript
// Http 已通过自动导入引入（来自 @your-scope/util）
const service = new Http({
  baseURL: import.meta.env.VITE_API_BASE_URL,
  timeout: 10000,
  interceptors: {
    response: {
      onFulfilled: (response) => {
        const { code, message, data } = response.data;
        if (code === 200) return data;
        ElMessage.error(message || '请求失败');
        return Promise.reject(new Error(message));
      },
      onRejected: (error) => {
        if (error.response) {
          const { status } = error.response;
          const messages = {
            401: '未授权,请重新登录',
            403: '权限不足',
            404: '请求资源不存在',
            500: '服务器错误'
          };
          ElMessage.error(messages[status] || '请求失败');
        } else {
          ElMessage.error('网络错误,请检查网络连接');
        }
        return Promise.reject(error);
      }
    }
  }
});
```

---

## 13. 自动导入配置

### 13.1 自动导入说明

项目已配置 `unplugin-auto-import` 和 `unplugin-vue-components`，以下内容无需手动导入：

### 13.2 自动导入的内容

```typescript
// 已自动导入，无需手动 import
// 1. Vue 核心 API: ref, reactive, computed, watch, onMounted 等
// 2. Vue Router: useRoute, useRouter
// 3. Pinia: defineStore, storeToRefs
// 4. VueUse: useEventListener, useMouse, useWindowSize 等
// 5. @your-scope/util: sleep, Http, Storage（部分常用函数）
// 6. vue-i18n: useI18n
// 7. 项目自定义目录:
//    - src/api/service/*.ts 中的接口方法
//    - src/composables/**/*.ts 中的组合式函数
//    - src/stores/**/*.ts 中的 Store
//    - src/utils/**/*.ts 中的工具函数
```

---

## 13. 自动导入配置

### 13.1 自动导入说明

项目已配置 `unplugin-auto-import` 和 `unplugin-vue-components`，以下内容无需手动导入：

### 13.2 自动导入的内容

```typescript
// 已自动导入，无需手动 import
// 1. Vue 核心 API: ref, reactive, computed, watch, onMounted 等
// 2. Vue Router: useRoute, useRouter
// 3. Pinia: defineStore, storeToRefs
// 4. VueUse: useEventListener, useMouse, useWindowSize 等
// 5. @your-scope/util: sleep, Http, Storage（部分常用函数）
// 6. vue-i18n: useI18n
// 7. 项目自定义目录:
//    - src/api/service/*.ts 中的接口方法
//    - src/composables/**/*.ts 中的组合式函数
//    - src/stores/**/*.ts 中的 Store
//    - src/utils/**/*.ts 中的工具函数
```

---

## 14. 变更记录

| 版本 | 日期 | 修改人 | 修改内容 |
|------|------|--------|----------|
| v1.0.0 | YYYY-MM-DD | [姓名] | 初始版本 |

---