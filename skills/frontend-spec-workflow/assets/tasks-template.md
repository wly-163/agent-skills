# 开发任务

## 文档信息

- **需求名称**: [填写需求名称]
- **创建日期**: [YYYY-MM-DD]
- **关联设计文档**: [设计文档路径]

---

> 每个任务包含：文件路径、任务目标、代码示例（基于design.md）、依赖关系、验收标准和开发提示，中文输出。

- [ ] 1. Create core interfaces in src/types/feature.ts
  - File: src/types/feature.ts
  - Define TypeScript interfaces for feature data structures
  - Extend existing base interfaces from base.ts
  - Purpose: Establish type safety for feature implementation
  - _Leverage: src/types/base.ts_
  - _Requirements: 1.1_
  - _Prompt: Role: TypeScript Developer specializing in type systems and interfaces | Task: Create comprehensive
    TypeScript interfaces for the feature data structures following requirements 1.1, extending existing base
    interfaces from src/types/base.ts | Restrictions: Do not modify existing base interfaces, maintain backward
    compatibility, follow project naming conventions | Success: All interfaces compile without errors, proper
    inheritance from base types, full type coverage for feature requirements_

- [ ] 2. Create base model class in src/models/FeatureModel.ts
  - File: src/models/FeatureModel.ts
  - Implement base model extending BaseModel class
  - Add validation methods using existing validation utilities
  - Purpose: Provide data layer foundation for feature
  - _Leverage: src/models/BaseModel.ts, src/utils/validation.ts_
  - _Requirements: 2.1_
  - _Prompt: Role: Backend Developer with expertise in Node.js and data modeling | Task: Create a base model class
    extending BaseModel and implementing validation following requirement 2.1, leveraging existing patterns from
    src/models/BaseModel.ts and src/utils/validation.ts | Restrictions: Must follow existing model patterns, do not
    bypass validation utilities, maintain consistent error handling | Success: Model extends BaseModel correctly,
    validation methods implemented and tested, follows project architecture patterns_

- [ ] 3. Add specific model methods to FeatureModel.ts
  - File: src/models/FeatureModel.ts (continue from task 2)
  - Implement create, update, delete methods
  - Add relationship handling for foreign keys
  - Purpose: Complete model functionality for CRUD operations
  - _Leverage: src/models/BaseModel.ts_
  - _Requirements: 2.2, 2.3_
  - _Prompt: Role: Backend Developer with expertise in ORM and database operations | Task: Implement CRUD methods and
    relationship handling in FeatureModel.ts following requirements 2.2 and 2.3, extending patterns from
    src/models/BaseModel.ts | Restrictions: Must maintain transaction integrity, follow existing relationship
    patterns, do not duplicate base model functionality | Success: All CRUD operations work correctly, relationships
    are properly handled, database operations are atomic and efficient_

- [ ] 4. Create model unit tests in tests/models/FeatureModel.test.ts
  - File: tests/models/FeatureModel.test.ts
  - Write tests for model validation and CRUD methods
  - Use existing test utilities and fixtures
  - Purpose: Ensure model reliability and catch regressions
  - _Leverage: tests/helpers/testUtils.ts, tests/fixtures/data.ts_
  - _Requirements: 2.1, 2.2_
  - _Prompt: Role: QA Engineer with expertise in unit testing and Jest/Mocha frameworks | Task: Create comprehensive
    unit tests for FeatureModel validation and CRUD methods covering requirements 2.1 and 2.2, using existing test
    utilities from tests/helpers/testUtils.ts and fixtures from tests/fixtures/data.ts | Restrictions: Must test both
    success and failure scenarios, do not test external dependencies directly, maintain test isolation | Success: All
    model methods are tested with good coverage, edge cases covered, tests run independently and consistently_

- [ ] 5. Create service interface in src/services/IFeatureService.ts
  - File: src/services/IFeatureService.ts
  - Define service contract with method signatures
  - Extend base service interface patterns
  - Purpose: Establish service layer contract for dependency injection
  - _Leverage: src/services/IBaseService.ts_
  - _Requirements: 3.1_
  - _Prompt: Role: Software Architect specializing in service-oriented architecture and TypeScript interfaces | Task:
    Design service interface contract following requirement 3.1, extending base service patterns from
    src/services/IBaseService.ts for dependency injection | Restrictions: Must maintain interface segregation
    principle, do not expose internal implementation details, ensure contract compatibility with DI container |
    Success: Interface is well-defined with clear method signatures, extends base service appropriately, supports all
    required service operations_

- [ ] 6. Implement feature service in src/services/FeatureService.ts
  - File: src/services/FeatureService.ts
  - Create concrete service implementation using FeatureModel
  - Add error handling with existing error utilities
  - Purpose: Provide business logic layer for feature operations
  - _Leverage: src/services/BaseService.ts, src/utils/errorHandler.ts, src/models/FeatureModel.ts_
  - _Requirements: 3.2_
  - _Prompt: Role: Backend Developer with expertise in service layer architecture and business logic | Task: Implement
    concrete FeatureService following requirement 3.2, using FeatureModel and extending BaseService patterns with
    proper error handling from src/utils/errorHandler.ts | Restrictions: Must implement interface contract exactly, do
    not bypass model validation, maintain separation of concerns from data layer | Success: Service implements all
    interface methods correctly, robust error handling implemented, business logic is well-encapsulated and testable_

- [ ] 7. Add service dependency injection in src/utils/di.ts
  - File: src/utils/di.ts (modify existing)
  - Register FeatureService in dependency injection container
  - Configure service lifetime and dependencies
  - Purpose: Enable service injection throughout application
  - _Leverage: existing DI configuration in src/utils/di.ts_
  - _Requirements: 3.1_
  - _Prompt: Role: DevOps Engineer with expertise in dependency injection and IoC containers | Task: Register
    FeatureService in DI container following requirement 3.1, configuring appropriate lifetime and dependencies using
    existing patterns from src/utils/di.ts | Restrictions: Must follow existing DI container patterns, do not create
    circular dependencies, maintain service resolution efficiency | Success: FeatureService is properly registered and
    resolvable, dependencies are correctly configured, service lifetime is appropriate for use case_

- [ ] 8. Create API endpoints
  - Design API structure
  - _Leverage: src/api/baseApi.ts, src/utils/apiUtils.ts_
  - _Requirements: 4.0_
  - _Prompt: Role: API Architect specializing in RESTful design and Express.js | Task: Design comprehensive API
    structure following requirement 4.0, leveraging existing patterns from src/api/baseApi.ts and utilities from
    src/utils/apiUtils.ts | Restrictions: Must follow REST conventions, maintain API versioning compatibility, do not
    expose internal data structures directly | Success: API structure is well-designed and documented, follows
    existing patterns, supports all required operations with proper HTTP methods and status codes_

- [ ] 8.1 Set up routing and middleware
  - Configure application routes
  - Add authentication middleware
  - Set up error handling middleware
  - _Leverage: src/middleware/auth.ts, src/middleware/errorHandler.ts_
  - _Requirements: 4.1_
  - _Prompt: Role: Backend Developer with expertise in Express.js middleware and routing | Task: Configure application
    routes and middleware following requirement 4.1, integrating authentication from src/middleware/auth.ts and error
    handling from src/middleware/errorHandler.ts | Restrictions: Must maintain middleware order, do not bypass
    security middleware, ensure proper error propagation | Success: Routes are properly configured with correct
    middleware chain, authentication works correctly, errors are handled gracefully throughout the request lifecycle_

- [ ] 8.2 Implement CRUD endpoints
  - Create API endpoints
  - Add request validation
  - Write API integration tests
  - _Leverage: src/controllers/BaseController.ts, src/utils/validation.ts_
  - _Requirements: 4.2, 4.3_
  - _Prompt: Role: Full-stack Developer with expertise in API development and validation | Task: Implement CRUD
    endpoints following requirements 4.2 and 4.3, extending BaseController patterns and using validation utilities
    from src/utils/validation.ts | Restrictions: Must validate all inputs, follow existing controller patterns, ensure
    proper HTTP status codes and responses | Success: All CRUD operations work correctly, request validation prevents
    invalid data, integration tests pass and cover all endpoints_

- [ ] 9. Add frontend components
  - Plan component architecture
  - _Leverage: src/components/BaseComponent.tsx, src/styles/theme.ts_
  - _Requirements: 5.0_
  - _Prompt: Role: Frontend Architect with expertise in React component design and architecture | Task: Plan
    comprehensive component architecture following requirement 5.0, leveraging base patterns from
    src/components/BaseComponent.tsx and theme system from src/styles/theme.ts | Restrictions: Must follow existing
    component patterns, maintain design system consistency, ensure component reusability | Success: Architecture is
    well-planned and documented, components are properly organized, follows existing patterns and theme system_

- [ ] 9.1 Create base UI components
  - Set up component structure
  - Implement reusable components
  - Add styling and theming
  - _Leverage: src/components/BaseComponent.tsx, src/styles/theme.ts_
  - _Requirements: 5.1_
  - _Prompt: Role: Frontend Developer specializing in React and component architecture | Task: Create reusable UI
    components following requirement 5.1, extending BaseComponent patterns and using existing theme system from
    src/styles/theme.ts | Restrictions: Must use existing theme variables, follow component composition patterns,
    ensure accessibility compliance | Success: Components are reusable and properly themed, follow existing
    architecture, accessible and responsive_

- [ ] 9.2 Implement feature-specific components
  - Create feature components
  - Add state management
  - Connect to API endpoints
  - _Leverage: src/hooks/useApi.ts, src/components/BaseComponent.tsx_
  - _Requirements: 5.2, 5.3_
  - _Prompt: Role: React Developer with expertise in state management and API integration | Task: Implement
    feature-specific components following requirements 5.2 and 5.3, using API hooks from src/hooks/useApi.ts and
    extending BaseComponent patterns | Restrictions: Must use existing state management patterns, handle loading and
    error states properly, maintain component performance | Success: Components are fully functional with proper state
    management, API integration works smoothly, user experience is responsive and intuitive_

- [ ] 10 Final integration and cleanup
  - Integrate all components
  - Fix any integration issues
  - Clean up code and documentation
  - _Leverage: src/utils/cleanup.ts, docs/templates/_
  - _Requirements: All_
  - _Prompt: Role: Senior Developer with expertise in code quality and system integration | Task: Complete final
    integration of all components and perform comprehensive cleanup covering all requirements, using cleanup utilities
    and documentation templates | Restrictions: Must not break existing functionality, ensure code quality standards
    are met, maintain documentation consistency | Success: All components are fully integrated and working together,
    code is clean and well-documented, system meets all requirements and quality standards_

- [ ] 11 代码质量检查和优化

**只针对本次需求新增和变更的代码进行检查，排除历史代码**

**第一步：确定检查范围**

在执行检查前，明确本次需求涉及的文件：

- 收集所有新增的文件（从上述任务中提取）
- 收集所有修改的文件（从上述任务中提取）
- 生成完整的变更文件列表

示例变更文件清单：

```
新增文件：
- src/views/feature-name/ComponentA.vue
- src/api/feature.ts

修改文件：
- src/router/index.ts
- src/types/index.ts
```

**检查项**（只针对变更文件列表中的文件）：

1. **TypeScript类型检查**:

   ```bash
   # 只检查变更的 .ts/.vue 文件，不检查整个项目
   pnpm type-check src/api/feature.ts
   pnpm type-check src/views/feature-name/ComponentA.vue
   ```

   - 确保无any类型，无类型错误

2. **ESLint检查**:

   ```bash
   # 只检查变更的文件，使用具体路径或通配符
   pnpm eslint src/api/feature.ts --fix
   pnpm eslint src/views/feature-name/*.vue --fix
   ```

   - 不要运行全项目扫描

3. **StyleLint检查**:

   ```bash
   # 只检查变更的 .vue 文件中的样式
   pnpm stylelint "src/views/feature-name/*.vue" --fix
   ```

4. **代码注释**:
   - 仅检查本次新增和修改的文件
   - 确保所有关键逻辑有中文注释
   - 不要求修改历史文件的注释

5. **文件行数**:
   - 只检查本次新增和修改的.vue文件
   - 确保除样式外单文件代码≤600行
   - 对历史文件不做强制要求

6. **调试代码**:

   ```bash
   # 只在变更文件所在目录中搜索
   grep -r "console.log" src/views/feature-name/
   grep -r "debugger" src/api/feature.ts
   ```

   - 只清理本次修改的文件中的调试代码
   - 不要扫描整个项目

7. **性能优化**（针对本次新增功能）:
   - 路由懒加载（新增路由）
   - 数据源defer（新增组件）
   - 表格虚拟滚动（新增表格组件）

8. **代码格式化**:
   ```bash
   # 只格式化变更的文件
   pnpm format src/api/feature.ts
   pnpm format src/views/feature-name/*.vue
   ```

**检查执行原则**:

- ✅ 只对变更文件列表中的文件执行检查和修复
- ❌ 不要扫描或修复历史代码中的规范问题
- ✅ 检查命令中明确指定文件路径或使用通配符限定范围
- ❌ 不要因为工具报告了历史问题就去修复它们
- ✅ 如果检查工具自动扫描全项目，只修复变更文件中的问题
