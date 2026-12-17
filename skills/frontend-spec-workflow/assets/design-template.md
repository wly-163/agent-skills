# 设计文档

> **智能详设模板**: 本模板会根据 Requirements 中勾选的模板类型，自动整合对应的页面模板（Page
> Template）和功能模板（Feature Template）

## 1.文档信息

- **需求名称**: [填写需求名称]
- **设计日期**: [YYYY-MM-DD]
- **关联需求文档**: [需求文档路径]

---

## 架构设计

### 技术栈选择

[设计如何遵循已记录的技术模式和标准，严格遵守 **project-guide** skill 中的技术架构（tech.md）约束来设计]

### 目录结构设计

具体实现严格按照目录结构设计来组织代码

[实现将如何遵循项目组织约定，严格遵守 **project-guide** skill 中的项目结构（structure.md）规范来组织]

### 数据流设计

[描述数据在组件间的流动方式]

- API调用 → 组件状态更新 → UI渲染
- 全局状态使用 Pinia Store 管理
- 局部状态使用 ref/reactive 管理
- 复杂业务逻辑抽离到 composables

---

## 组件设计

### 核心组件清单

根据 Requirements 中勾选的页面类型，以下是对应的组件设计：

#### 通用组件说明

所有页面组件必须：

1. 使用 `<script setup lang="ts">` 语法
2. 通过 `defineOptions({name: 'ComponentName'})` 定义组件名称
3. Props 使用 `defineProps<IProps>()` 定义类型
4. Emits 使用 `defineEmits<IEmits>()` 定义类型
5. 配置数据抽离到独立的 config 文件或 composable

#### UI 组件选择优先级

- **⭐ 重要：严格遵循以下优先级顺序**
- **⭐ 重要：除了自定义组件外，其他组件库中的组件已全局注册，无需手动引入**

> import { MdMessage, MdMessageBox } from 'your-design-system';

```
优先级： mftp-ui-pc-vue3 (bl-*) > YourDesignSystem (md-*) > 自定义组件
```

#### 第一优先级：mftp-ui-pc-vue3 业务组件库

- **组件前缀**: `bl-`（如 `bl-query-page`、`bl-table`、`bl-form`）
- **说明**: 金融科技业务组件库，提供列表页、表单、表格等业务组件
- **文档**: 参考 **mftp-ui-component-library** skill
- **核心组件**：
  - `bl-query-page`: 列表页容器组件
  - `bl-table`: 表格组件
  - `bl-form`: 表单组件
  - `bl-form-col-item`: 表单项组件

#### 第二优先级：YourDesignSystem 基础组件库

- **组件前缀**: `md-`（如 `md-button`、`md-input`、`md-dialog`）
- **说明**: 你的设计系统，基于 Element Plus 改造
- **文档**: 参考 **your-design-system-helper** skill
- **核心组件**：
  - `md-button`: 按钮
  - `md-input`: 输入框
  - `md-select`: 下拉选择
  - `md-dialog`: 对话框
  - `md-message`: 消息提示
  - `md-table`: 表格

#### 第三优先级：自定义组件

- **说明**: 仅在前两个组件库都无法满足需求时才自定义开发
- **要求**: 必须充分复用，放在 `src/components/` 目录
- **分类**：
  - 基础组件 → `src/components/baseCom/`
  - 业务组件 → `src/components/bussCom/`

---

<!--
  以下部分会根据 Requirements 中勾选的模板类型自动插入对应的详设模板
  AI Assistant 会在生成 Design 文档时，根据需求自动决策并插入以下内容：

  页面模板（Page Template）- 完整页面开发设计：
  1. 如果勾选了【列表页开发】，插入 list-page-template.md 的内容
  2. 如果勾选了【详情页开发】，插入 detail-page-template.md 的内容

  功能模板（Feature Template）- 功能模块开发指导：
  3. 如果勾选了【导出功能】，插入 export-feature-template.md 的内容
  4. 如果勾选了【导入功能】，插入 import-dialog-feature-template.md 的内容
  5. 如果勾选了【数据源功能】，插入 selector-datasource-feature-template.md 的内容
  6. 如果勾选了【地址选择功能】，插入 address-feature-template.md 的内容
  7. 如果勾选了【地址级联选择功能】，插入 address-cascader-feature-template.md 的内容
  8. 如果勾选了【审批流功能】，插入 flow-feature-template.md 的内容
  9. 如果勾选了【脱敏文本功能】，插入 mask-text-feature-template.md 的内容
  10. 如果勾选了【表格上传功能】，插入 table-upload-feature-template.md 的内容
  11. 如果勾选了【上传功能】，插入 upload-feature-template.md 的内容
  12. 如果勾选了【富文本功能】，插入 rich-text-feature-template.md 的内容
-->

## 模块详细设计

### 自动决策说明

**根据 Requirements 文档中「模板类型识别」部分勾选的类型，AI 将自动整合以下对应的详设模板：**

#### 页面模板（Page Template）- 完整页面开发设计

- ✅ **列表页开发** → 引入 `list-page-template.md` 的完整页面设计
- ✅ **详情页开发** → 引入 `detail-page-template.md` 的完整页面设计

#### 功能模板（Feature Template）- 功能模块开发指导

- ✅ **导出功能** → 引入 `export-feature-template.md` 的功能开发指导
- ✅ **导入功能** → 引入 `import-dialog-feature-template.md` 的功能开发指导
- ✅ **数据源功能** → 引入 `selector-datasource-feature-template.md` 的功能开发指导
- ✅ **地址选择功能** → 引入 `address-feature-template.md` 的功能开发指导
- ✅ **地址级联选择功能** → 引入 `address-cascader-feature-template.md` 的功能开发指导
- ✅ **审批流功能** → 引入 `flow-feature-template.md` 的功能开发指导
- ✅ **脱敏文本功能** → 引入 `mask-text-feature-template.md` 的功能开发指导
- ✅ **表格上传功能** → 引入 `table-upload-feature-template.md` 的功能开发指导
- ✅ **上传功能** → 引入 `upload-feature-template.md` 的功能开发指导
- ✅ **富文本功能** → 引入 `rich-text-feature-template.md` 的功能开发指导

---

**重要：在读取模版进行设计的过程中，模版中如提供了最佳实践或者demo示例，可以直接按照提供的代码来设计和开发**

### 模块1: [根据需求自动插入对应模板的详细设计]

<!--
  AI Assistant 请在这里插入对应的模板内容：
  1. 分析 Requirements 文档中勾选的页面类型
  2. 读取对应的模板文件
  3. 将模板内容整合到这里
  4. 如果有多个类型勾选，按顺序依次插入
-->

**提示给 AI Assistant**:

```
请执行以下步骤：
1. 读取 Requirements 文档，识别「模板类型识别」中勾选的类型
2. 根据勾选情况，依次读取对应的模板文件：

   页面模板（Page Template）- 完整页面开发：
   - 列表页开发 → list-page-template.md
   - 详情页开发 → detail-page-template.md

   功能模板（Feature Template）- 功能模块开发：
   - 导出功能 → export-feature-template.md
   - 导入功能 → import-dialog-feature-template.md
   - 数据源功能 → selector-datasource-feature-template.md
   - 地址选择功能 → address-feature-template.md
   - 地址级联选择功能 → address-cascader-feature-template.md
   - 审批流功能 → flow-feature-template.md
   - 脱敏文本功能 → mask-text-feature-template.md
   - 表格上传功能 → table-upload-feature-template.md
   - 上传功能 → upload-feature-template.md
   - 富文本功能 → rich-text-feature-template.md

3. 将模板内容按顺序整合到「模块详细设计」部分
4. 保持每个模板的完整结构，包括所有表格、代码示例等
5. 为每个模块添加明确的分隔和标题
```

---

## API 集成设计

### API定义规范

所有 API 必须放在 `src/api/modules/[module].ts`，遵循以下标准模式规范：

#### 1. 创建 HTTP 服务实例

在 `src/api/service/` 目录下创建服务实例：

```typescript
// src/api/service/testSetHttp.ts
import createHttp from './createHttp';

// 创建 HTTP 实例
// 参数1: baseURL - API 基础路径
// 参数2: ajaxSuccessCode - 成功状态码（默认 0）
const testSetHttp = createHttp('/test-set-api', '000000');

export default testSetHttp;
```

#### 2. 定义 API 接口

在 `src/api/modules/[module]/` 目录下定义具体的 API 接口：

```typescript
// src/api/testSet/index.ts
import testSetHttp from '../service/testSetHttp';
import type { TestSetListParams, TestSetListResponse } from '@/typings/testSet';

/**
 * 获取测试集列表
 * @param params 查询参数
 * @returns 测试集列表数据
 */
export function fetchTestSetList(params: TestSetListParams) {
  return testSetHttp.post<TestSetListResponse>({
    url: '/testSet/list',
    data: params,
  });
}

/**
 * 获取测试集详情
 * @param id 测试集ID
 * @returns 测试集详情数据
 */
export function fetchTestSetDetail(id: number) {
  return testSetHttp.post({
    url: '/testSet/detail',
    data: { id },
  });
}

/**
 * 创建测试集
 * @param data 测试集数据
 * @returns 创建结果
 */
export function createTestSet(data: any) {
  return testSetHttp.post({
    url: '/testSet/create',
    data,
  });
}

/**
 * 更新测试集
 * @param data 测试集数据
 * @returns 更新结果
 */
export function updateTestSet(data: any) {
  return testSetHttp.post({
    url: '/testSet/update',
    data,
  });
}

/**
 * 删除测试集
 * @param id 测试集ID
 * @returns 删除结果
 */
export function deleteTestSet(id: number) {
  return testSetHttp.post({
    url: '/testSet/delete',
    data: { id },
  });
}
```

#### 3. 类型定义

在 `src/typings/` 目录下定义类型：

```typescript
// src/typings/testSet.d.ts

/**
 * 测试集列表查询参数
 */
export interface TestSetListParams {
  page: number;
  pageSize: number;
  keyword?: string;
  status?: string;
}

/**
 * 测试集列表响应数据
 */
export interface TestSetListResponse {
  list: TestSetItem[];
  total: number;
}

/**
 * 测试集项
 */
export interface TestSetItem {
  id: number;
  name: string;
  description: string;
  status: string;
  createdAt: string;
}
```

### API 调用规范

在组件中调用 API：

```typescript
// 在组件中使用
import { fetchTestSetList, fetchTestSetDetail } from '@/api/modules/testSet';

// 列表查询
const loadList = async () => {
  const res = await fetchTestSetList({
    page: 1,
    pageSize: 10,
    keyword: '',
  });
  tableData.value = res.data.list;
  total.value = res.data.total;
};

// 详情查询
const loadDetail = async (id: number) => {
  const res = await fetchTestSetDetail(id);
  formData.value = res.data;
};
```

**注意事项**：

1. ✅ HTTP 实例已全局处理错误，无需额外 try-catch
2. ✅ 已全局处理未登录跳转，无需手动判断
3. ✅ 直接使用返回的 data 即可
4. ❌ 不要判断 `code === '0'`（已在 createHttp 中配置）
5. ❌ 不要使用 try-catch 包裹（除非有特殊业务逻辑）

---

## 安全设计

### 按钮权限控制设计

所有按钮未特殊说明都必须使用权限控制：

```vue
<template>
    <md-button
        v-auth="'testSet:add'"
        type="primary"
        @click="handleAdd"
    >
        新增
    </md-button>
</template>
```

### 数据安全

- 敏感数据不在前端存储
- 防止 XSS：使用 v-text 而非 v-html

---

## 性能优化

### 性能优化策略

1. **代码分割**: 路由懒加载

    ```typescript
    const Component = () => import('./component.vue');
    ```

2. **列表优化**: 大数据量使用虚拟滚动
3. **防抖节流**: 搜索输入使用防抖
4. **缓存策略**: Keep-alive 缓存列表页，数据缓存
5. **图片优化**: 懒加载 + WebP格式
6. **计算属性缓存**: 合理使用 `computed`
7. **CDN 加速**: 静态资源使用 CDN
8. **接口并发**: 多个独立接口使用 `Promise.all`

### 性能指标

- 首屏加载 < 2s
- 列表渲染 < 500ms
- 表单提交 < 1s

---

## 功能交互说明

**此部分在实际设计文档中要保留，提供对代码生成过程中的重要指引**

### 表单控件类型映射表

表单控件支持的类型（type）与对应组件的映射关系如下：

| 类型            | 组件                              | 描述                                   |
| --------------- | --------------------------------- | -------------------------------------- |
| input           | md-input                          | 输入框                                 |
| textarea        | bl-input (type="textarea")        | 多行文本输入框                         |
| select          | md-select                         | 下拉选择框                             |
| numberInput     | md-input-number                   | 数字输入框                             |
| time            | md-time-select                    | 时间选择器                             |
| date            | md-date-picker                    | 日期选择器                             |
| dateRange       | md-date-picker (type="daterange") | 日期范围选择器                         |
| switch          | md-switch                         | 开关                                   |
| checkbox        | md-checkbox                       | 多选框                                 |
| radio           | md-radio                          | 单选框                                 |
| component       | 取 bindComponent 属性中传入的组件 | 动态组件                               |
| slot            | 插槽                              | 用 slotName 指定的插槽渲染             |
| 默认值          | div                               |                                        |

特殊说明：textarea 文本域，使用

```typescript
{
  type: 'input',
  prop: 'description',
  label: '描述',
  attributes: {
    type: 'textarea',
    maxlength: 500,
    rows: 4,
    placeholder: '请输入描述',
    fullscreen: true,
  },
  span: 24,
}
```

### 路由参数传递

```typescript
// ✅ 推荐：使用 query 传递参数
router.push({
  path: '/testSet/detail',
  query: {
    id: 123,
    mode: 'edit',
  },
});

// ❌ 避免：使用 params 传递参数（刷新会丢失）
router.push({
  name: 'testSetDetail',
  params: {
    id: 123,
  },
});
```

### 消息提示使用

```typescript
import { MdMessage, MdMessageBox } from 'your-design-system';

// 成功提示
MdMessage.success('操作成功');

// 错误提示
MdMessage.error('操作失败');

// 警告提示
MdMessage.warning('请注意');

// 确认对话框
MdMessageBox.confirm('确定要删除吗？', '提示', {
  confirmButtonText: '确定',
  cancelButtonText: '取消',
  type: 'warning',
}).then(() => {
  // 确认操作
}).catch(() => {
  // 取消操作
});
```

## AI 助手使用指南

### 如何使用本模板

当 AI Assistant 需要生成 Design 文档时，请按以下流程：

1. **读取 Requirements 文档**

    - 定位到「模板类型识别」部分
    - 识别哪些类型被勾选（marked with [x]）

2. **加载对应模板**

    - 列表页开发 → 读取 `list-page-template.md`
    - 详情页开发 → 读取 `detail-page-template.md`
    - 导出功能 → 读取 `export-feature-template.md`
    - 导入功能 → 读取 `import-dialog-feature-template.md`

    ...更多

3. **整合模板内容**

    - 将模板内容插入到「模块详细设计」部分
    - 保持模板的完整结构（表格、代码块、说明等）
    - 为每个模块添加清晰的分隔标题

4. **填充具体信息**

    - 根据 Requirements 填充具体的业务信息
    - 补充API接口详细信息
    - 完善组件设计细节

5. **验证完整性**
    - 确保所有必要的模板都已引入
    - 检查表格、代码格式是否正确
    - 验证信息的一致性

### 示例：多模板整合

如果 Requirements 中勾选了【列表页开发】和【导出功能】，则：

```markdown
## 模块详细设计

### 模块1: 列表页设计

<!-- 此处插入 list-page-template.md 的完整内容 -->

[列表页的所有设计细节：搜索条件、功能按钮、表格列表等]

---

### 模块2: 导出功能设计

<!-- 此处插入 export-feature-template.md 的完整内容 -->

[导出功能的所有设计细节：导出方案选择、配置说明等]
```

---

## 总结

本设计文档提供了智能化的模板决策机制，AI Assistant 会根据需求自动选择和组合合适的详设模板，确保：

1. ✅ **完整性**: 所有必要的设计细节都被覆盖
2. ✅ **一致性**: 遵循项目统一的设计规范和编码标准
3. ✅ **可维护性**: 清晰的结构便于后续维护和更新
4. ✅ **可追溯性**: 设计决策有明确的依据和参考

---