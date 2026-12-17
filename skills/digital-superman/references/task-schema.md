# Task JSON Schema

## Format

```json
{
  "tasks": [
    {
      "id": "task-001",
      "name": "Task Name",
      "prompt": "The prompt for Claude CLI",
      "model": "claude-sonnet-4-6",
      "workdir": "/absolute/path/to/project"
    }
  ]
}
```

## Fields

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `id` | string | Yes | Unique task identifier, used in logs and reports |
| `name` | string | Yes | Human-readable task name for console display |
| `prompt` | string | Yes | The prompt passed to `claude -p` |
| `model` | string | Yes | Model identifier |
| `workdir` | string | No | Working directory for task execution. **Use absolute paths.** Defaults to current directory |

## Validation Rules

- `tasks` array must exist and be non-empty
- All required fields must be present and non-empty for each task
- Task `id` values must be unique across the entire file
- `model` must be a valid Claude model identifier

## Available Models

| Model | Identifier |
|-------|-----------|
| Claude Opus 4.6 | `claude-opus-4-6` |
| Claude Sonnet 4.6 | `claude-sonnet-4-6` |
| Claude Haiku 4.5 | `claude-haiku-4-5-20251001` |

## Example: Batch Code Review

```json
{
  "tasks": [
    {
      "id": "review-auth",
      "name": "审查认证模块",
      "prompt": "审查 src/auth/ 目录下的代码质量和安全性，给出改进建议",
      "model": "claude-sonnet-4-6",
      "workdir": "/path/to/project"
    },
    {
      "id": "review-api",
      "name": "审查API层",
      "prompt": "审查 src/api/ 目录下的接口设计和错误处理，给出改进建议",
      "model": "claude-sonnet-4-6",
      "workdir": "/path/to/project"
    },
    {
      "id": "review-db",
      "name": "审查数据层",
      "prompt": "审查 src/db/ 目录下的数据库操作，检查SQL注入风险和性能问题",
      "model": "claude-sonnet-4-6",
      "workdir": "/path/to/project"
    }
  ]
}
```

## Example: Multi-Step Automation

```json
{
  "tasks": [
    {
      "id": "step-1-scaffold",
      "name": "搭建项目结构",
      "prompt": "创建一个 Express + TypeScript 项目，包含 src/routes、src/middleware、src/models 目录",
      "model": "claude-sonnet-4-6",
      "workdir": "/path/to/new-project"
    },
    {
      "id": "step-2-implement",
      "name": "实现用户模块",
      "prompt": "实现用户注册和登录的 REST API，包含 JWT 认证",
      "model": "claude-sonnet-4-6",
      "workdir": "/path/to/new-project"
    },
    {
      "id": "step-3-test",
      "name": "编写测试",
      "prompt": "为用户注册和登录 API 编写完整的单元测试和集成测试",
      "model": "claude-sonnet-4-6",
      "workdir": "/path/to/new-project"
    }
  ]
}
```

## Example: Multi-Model Comparison

```json
{
  "tasks": [
    {
      "id": "opus-review",
      "name": "Opus审查",
      "prompt": "审查 src/core/engine.ts 的架构设计，给出详细改进方案",
      "model": "claude-opus-4-6",
      "workdir": "/path/to/project"
    },
    {
      "id": "sonnet-review",
      "name": "Sonnet审查",
      "prompt": "审查 src/core/engine.ts 的架构设计，给出详细改进方案",
      "model": "claude-sonnet-4-6",
      "workdir": "/path/to/project"
    },
    {
      "id": "haiku-review",
      "name": "Haiku审查",
      "prompt": "审查 src/core/engine.ts 的架构设计，给出详细改进方案",
      "model": "claude-haiku-4-5-20251001",
      "workdir": "/path/to/project"
    }
  ]
}
```

## Tips for Writing Prompts

- Each task's prompt is passed directly to `claude -p`, so it should be **self-contained**
- Include file paths, directory names, or any context the model needs
- Be specific about the expected output format
- For tasks that build on each other, ensure earlier tasks create the files/structure that later tasks depend on
