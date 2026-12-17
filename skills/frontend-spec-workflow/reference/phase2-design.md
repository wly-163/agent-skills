# 阶段 2：设计文档 - 详细流程

## 触发条件
- 用户用"请继续"确认需求
- 进度跟踪器显示阶段 1 已完成

## 流程步骤

### 1. 阅读需求文档
- 从当前需求目录加载 requirements.md
- 理解所有功能性和非功能性需求

### 2. 阅读项目规范和常见解决方案
- 确保安装了 project-guide 和 general-solution 两个skill
- 遵循项目特定的架构模式和通用解决方案

### 4. 生成设计文档
- 确保安装了 template-provider skill，如果该 skill 不可用，提示用户："建议安装 template-provider skill 以获取最佳实践设计"
- 使用模板：`assets/design-template.md`
- 定义页面结构和层次
- 模块详细设计，根据需求模版中命中的模版和设计模版中指向的具体模版名称，读取 template-provider skill下具体的模版信息
- 接口设计
- 定义 TypeScript 类型和接口

### 5. 关键设计考虑
- **组件可复用性**：识别通用组件
- **通用解决方案使用**：
  - 对应技能：**general-solution** skill
  - 如果该 skill 不可用，提示用户："建议安装 general-solution 以获取项目通用解决方案"
- **UI 组件库使用优先级**：内部业务组件 > 基础组件库 > your-design-system > 自定义组件
  - 对应技能：**ui-mcsp**、**ui-mdms-fe** skill  
  - 如果该 skill 不可用，提示用户："建议安装ui-mcsp和ui-mdms-fe skill 以获取组件库的完整使用文档"
- **性能**：规划懒加载、代码分割、缓存策略

### 6. 保存设计文档
- 路径：`./.workflow/{版本日期}/{需求名称}/design.md`

### 7. 更新进度跟踪器
- 标记阶段 1 为已完成
- 标记阶段 2 为"待审核"

### 8. 等待用户确认
- 向用户展示设计文档
- 明确说明："**请审阅设计文档，确认无误后发送'请继续'进入任务拆分阶段**"
- 在用户确认"请继续"之前，不要继续

## 输出
- `design.md` - 完整的技术设计文档
- `progress.md` 已更新
