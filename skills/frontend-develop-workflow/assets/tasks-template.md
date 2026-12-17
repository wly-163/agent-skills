# 开发任务

## 文档信息

- **需求名称**: [填写需求名称]
- **创建日期**: [YYYY-MM-DD]
- **所属子包**: [如适用,填写子包名称]
- **关联设计文档**: [设计文档路径]
- **设计稿基本信息**: 
  - file_id: [从需求文档获取]
  - 主图层 layer_id: [从需求文档获取]
  - **说明**: 如需求文档中包含子图层列表,请在各任务中关联对应的子图层 layer_id

---

## 任务选择原则

> **重要提示**: 
> 
> - 本模板列出的任务类型仅供参考，应根据实际需求情况选择所需的任务类型
> - **"代码规范检查"任务是必须的**，无论项目规模大小都必须包含此任务
> - 根据需求的复杂度和特点，可以灵活选择以下任务类型的组合：
>   - 状态管理（如需要全局状态管理）
>   - API 接口封装（如需要后端数据交互）
>   - 页面开发（根据实际页面数量）
>   - 组件开发（如需要可复用的自定义组件）
>   - 工具函数开发（如需要项目特定的工具函数）
>   - 联调（如需要与后端接口联调）
>   - 代码规范检查（**必须包含**）

---

## 设计稿子图层关联说明

> **关联原则**:
> 
> 如果需求文档中包含设计稿子图层列表（`3.2 子图层列表`），请按照以下原则将子图层关联到对应的任务：
> 
> 1. **页面开发任务**：关联整个页面的 layer_id 或主要布局的 layer_id
> 2. **组件开发任务**：关联该组件对应的子图层 layer_id（如表单区域、表格区域、按钮组等）
> 3. **功能模块任务**：关联该模块相关的一个或多个子图层 layer_id
> 
> **关联格式示例**:
> ```markdown
> - **设计稿关联**: 
>   - file_id: xxxxx
>   - layer_id: 951:09794
>   - 说明: 用户管理主页面整体布局
> ```
> 
> **特殊情况**:
> - 如果需求文档中**没有子图层信息**（标注了"**子图层信息待补充**"），则只关联主图层的 file_id 和 layer_id
> - 或在任务的设计稿关联中标注 "设计稿信息待补充"

---

## 任务列表

### 任务1: 状态管理

#### 任务 1.1: Store 配置

- [ ] **任务描述**: 配置 Pinia,创建全局 Store
- **依赖任务**: 任务 1.3
- **验收标准**:
  - [ ] Pinia 配置完成
  - [ ] User Store 创建完成
  - [ ] Permission Store 创建完成(如需要)
  - [ ] Config Store 创建完成(如需要)
  - [ ] Store 持久化配置(如需要)

**实现细节**:

1. **User Store** (`stores/user.ts`):
   - 用户信息管理
   - 登录/登出逻辑
   - Token 管理
   - 用户权限信息

2. **Permission Store** (`stores/permission.ts`):
   - 权限路由管理
   - 角色权限管理
   - 按钮权限控制

3. **Config Store** (`stores/config.ts`):
   - 应用配置管理
   - 主题设置
   - 语言设置

---

### 任务2: API 接口封装

#### 任务 2.1: API 模块划分

- [ ] **任务描述**: 根据设计文档创建 API 模块
- **依赖任务**: 任务 1.3
- **验收标准**:
  - [ ] API 目录结构创建完成
  - [ ] 各模块 API 文件创建完成
  - [ ] 类型定义完成
  - [ ] 统一导出配置完成

**实现细节**:

```typescript
// api/ 目录结构
├── api/            # API 接口（按业务模块划分）
│   ├── [业务模块]/    # 业务模块
│   │   └── index.ts    # 业务模块统一导出入口
│   ├── service/    # http请求实例模块
│   └── common/     # 通用接口
```

**API 模块示例**:
```typescript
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

### 任务3: 页面开发

> **注意**: 请根据具体需求细化页面开发任务,每个页面单独建立一个任务

#### 任务 3.1: [页面名称] 页面开发

- [ ] **任务描述**: 开发 [页面名称] 页面
- **设计稿关联**: 
  - file_id: [填写 file_id,通常与文档信息中的 file_id 相同]
  - layer_id: [填写该页面对应的 layer_id。如需求文档有子图层列表,选择页面对应的子图层;否则使用主图层 layer_id]
  - 说明: [简要说明该图层对应的页面内容,如"用户管理主页面整体布局"]
- **依赖任务**: 任务 1.1, 任务 2.1
- **验收标准**:
  - [ ] 页面布局完成
  - [ ] 所有UI组件实现完成
  - [ ] 数据交互功能完成
  - [ ] 表单验证完成
  - [ ] 错误处理完成
  - [ ] 加载状态处理完成
  - [ ] 响应式适配完成
  - [ ] 符合设计规范

**实现细节**:

1. **页面结构**:
   - 路由路径: `/xxx`
   - 组件路径: `views/[PageName].vue`
   - 相关组件: [列出页面内的子组件]

2. **功能点**:
   - [ ] 功能点 1: [描述]
   - [ ] 功能点 2: [描述]
   - [ ] 功能点 3: [描述]

3. **数据流**:
   - 调用的 API: [列出]
   - 使用的 Store: [列出]
   - 状态管理: [描述]

4. **交互逻辑**:
   - [描述主要的交互流程]

**技术要点**:
- 使用 Composition API
- 使用 TypeScript 类型定义
- 优先使用 @your-scope/util 工具函数
- 使用 @your-scope/ui-vue3 或 your-design-system 组件
- 遵循项目编码规范
- 页面样式优先使用项目样式变量和 Mixin
- 响应式设计适配多种屏幕尺寸

---

#### 任务 3.2: [页面名称] 页面开发

[按照任务 3.1 的结构补充]

---

### 任务4: 组件开发

> **注意**: 请根据具体需求细化组件开发任务,每个通用组件单独建立一个任务

#### 任务 4.1: [组件名称] 组件开发

- [ ] **任务描述**: 开发可复用的 [组件名称] 组件
- **设计稿关联**: 
  - file_id: [填写 file_id,通常与文档信息中的 file_id 相同]
  - layer_id: [填写该组件对应的子图层 layer_id。如需求文档有子图层列表,选择组件对应的子图层;否则使用主图层 layer_id 或标注"设计稿信息待补充"]
  - 说明: [简要说明该图层对应的组件内容,如"用户信息表单区域"、"操作按钮组"等]
- **依赖任务**: [填写]
- **验收标准**:
  - [ ] 组件功能完整
  - [ ] Props 定义清晰
  - [ ] Emits 定义清晰
  - [ ] Slots 定义清晰(如需要)
  - [ ] 组件文档完善
  - [ ] 类型定义完整
  - [ ] 可复用性强
  - [ ] 组件样式使用项目变量和 Mixin
  - [ ] 响应式设计

**实现细节**:

1. **组件信息**:
   - 组件路径: `components/[ComponentName].vue`
   - 组件类型: [业务组件/通用组件/布局组件]
   - 使用场景: [描述]

2. **Props 定义**:
```typescript
interface Props {
  prop1: string;        // 描述
  prop2?: number;       // 描述
  prop3: DataType;      // 描述
}
```

3. **Emits 定义**:
```typescript
interface Emits {
  (e: 'update:modelValue', value: string): void;
  (e: 'change', value: string): void;
}
```

4. **Slots 定义**:
```typescript
// 具名插槽
<slot name="header"></slot>
<slot name="content"></slot>

// 作用域插槽
<slot name="item" :item="item" :index="index"></slot>
```

---

### 任务5: 工具函数开发

#### 任务 5.1: 自定义工具函数开发

- [ ] **任务描述**: 开发项目特定的工具函数(优先使用 @your-scope/util)
- **依赖任务**: 任务 1.3
- **验收标准**:
  - [ ] 工具函数实现完成
  - [ ] 函数注释完善
  - [ ] 类型定义完整
  - [ ] 单元测试覆盖(可选)

**实现细节**:

> **重要**: 优先检查 @your-scope/util 是否已提供相关功能,避免重复造轮子

**需要开发的工具函数**:
1. [函数名]: [功能描述]
2. [函数名]: [功能描述]
3. [函数名]: [功能描述]

---

### 任务6: 联调

#### 任务 6.1: 接口联调

- [ ] **任务描述**: 与后端进行接口联调,确保数据交互正常
- **依赖任务**: 所有功能开发完成
- **验收标准**:
  - [ ] 所有接口调用正常
  - [ ] 错误处理正确
  - [ ] 异常场景处理完整
  - [ ] 接口文档更新

**联调清单**:
- [ ] 接口 1: [接口名称] - [状态]
- [ ] 接口 2: [接口名称] - [状态]
- [ ] 接口 3: [接口名称] - [状态]

---

### 任务7: 代码规范检查

#### 任务 7.1: 代码规范检查

- [ ] **任务描述**: 代码审查,修复问题,优化代码质量
- **依赖任务**: 所有开发任务完成
- **执行检查命令**：
  - monorepo工程：
    - [ ] oxfmt 代码格式化：pnpm --filter [子包名称] run oxfmt
    - [ ] oxlint检查：pnpm --filter [子包名称] run oxlint
    - [ ] eslint检查：pnpm --filter [子包名称] run eslint
    - [ ] stylelint检查：pnpm --filter [子包名称] run stylelint
  - monorepo工程：
    - [ ] oxfmt 代码格式化：pnpm run oxfmt
    - [ ] oxlint检查：pnpm run oxlint
    - [ ] eslint检查：pnpm run eslint
    - [ ] stylelint检查：pnpm run stylelint
- **异常情况**：
  - 如果找不到对应的命令，请询问用户

---

## 变更记录

| 版本 | 日期 | 修改人 | 修改内容 |
|------|------|--------|----------|
| v1.0.0 | YYYY-MM-DD | [姓名] | 初始版本 |