# Step Format Rules

Rules for formatting both execution steps and check steps in spec-plan.md.

## General Format

- Use `- [ ]` checkbox format for both execution and check steps
- Execution steps and check steps are independent lists — no 1:1 pairing required
- **No `[HUMAN]` tags** — all checks must be CLI-automatable; human verification is handled separately by sdd-plan-human-verify skill

## Check Step Format

Every check step MUST include an executable command and expected result:

```
- [ ] 检查描述
  - `可执行的验证命令`
  - 预期: 预期输出描述
```

## Examples

```
- [ ] 验证 API 返回正确的用户信息
  - `curl -s http://localhost:3001/api/auth/me -H 'Authorization: Bearer TOKEN' | jq .userCode`
  - 预期: 返回 "chenwx57"

- [ ] 验证前端构建无错误
  - `cd key-portal/web && npm run build 2>&1 | tail -5`
  - 预期: 输出包含 "built in" 且无 error

- [ ] 验证数据库迁移成功
  - `npx prisma migrate status 2>&1 | grep -c "applied"`
  - 预期: 输出大于 0，无 pending migrations

- [ ] 验证新增路由可访问
  - `curl -s -o /dev/null -w "%{http_code}" http://localhost:3001/api/new-endpoint`
  - 预期: 返回 200 或 401（需认证），不返回 404
```

## Precise Instructions Rule

Plan execution steps must be precise enough for a weak model to execute mechanically. Each step MUST include:

1. **Target**: exact file path and method/function name
2. **Location**: where to insert or modify (e.g., "after the whitelist check at ~L115", "at the beginning of the check() method")
3. **Content**: key logic description or pseudocode snippet showing what to write
4. **Rationale**: brief why (1 line) — helps the executing agent handle edge cases

Vague conditional language is **prohibited** in execution steps:
- "如果...则..." / "若...则..."
- "如需要..." / "视情况而定..."
- "排查...确认是否..."

When the spec-design.md contains such language, the plan generator must confirm the actual state (by reading code/docs in Step 3) and write a definitive instruction.

**Prohibited** example:
```
- [ ] 排查转移场景是否已有调用 getDmsFlag 的 checker，如果已有则复用，如果没有则新增
```

**Correct** example:
```
- [ ] 在 TransferCheckChain 中新增 getDmsFlag 校验调用
  - 位置: TransferRefactorConvergedServiceImpl.transferRefactor() 的校验链构建处（~L230）
  - 经代码确认，转移校验链中当前没有 DmsFlagChecker，需新增
  - 在 checkChain.addChecker() 调用序列末尾追加: `checkChain.addChecker(dmsFlagChecker)`
  - 原因: 转移场景需要与排车场景相同的逆向直控卡控
```

## Unit Test Step Format

Each non-Acceptance Task MUST include a unit test as its **last execution step**. Format:

```
- [ ] 为 [被测模块/函数] 编写单元测试
  - 测试文件: `exact/path/to/test-file`
  - 测试场景:
    - [scenario 1]: [input] → [expected output/behavior]
    - [scenario 2]: [input] → [expected output/behavior]
    - [edge case]: [input] → [expected output/behavior]
  - 运行命令: `test runner command targeting this specific test file`
  - 预期: 所有测试通过
```

Choose the test framework and runner command based on the project's actual setup. If no test infrastructure exists, the first Task should set it up.

## Check Commands

Check step commands should use the project's actual build and test tooling. Grep-based checks are valid for structural verification (confirming imports, exports, function signatures). Logic correctness must be verified by running actual tests.

Check steps should combine three layers:
1. **Structural checks** (grep/find) — verify files exist, exports present, imports correct
2. **Behavioral checks** (test runner) — verify logic correctness via unit tests
3. **Build checks** (compiler/bundler) — verify no compilation or type errors

## Background Section Format

Every non-Acceptance Task MUST start with a `**背景:**` section. Content structure:

```
**背景:**
[业务语境] — 本 Task 实现什么用户可感知的功能或解决什么问题
[修改原因] — 当前代码状态 vs 期望状态的差距
[上下游影响] — 本 Task 的输出被哪些 Task/模块依赖，本 Task 依赖哪些前置 Task 的输出
```

Keep it to 2-4 lines. It provides the executing agent with context for better decision-making at boundaries, not a repeat of the spec.
