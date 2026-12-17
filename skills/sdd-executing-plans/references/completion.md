# Completion

**Always runs — whether execution completed successfully or was blocked.**

## Resource Cleanup

Terminate all background services started during execution. **Only clean up processes started by this skill** — never touch pre-existing services.

- For each port used by a service this skill started, run via `Bash`: `lsof -ti:PORT | xargs kill 2>/dev/null`
- If still alive after 2s, use `kill -9`
- If no services were started during execution, skip cleanup entirely

Output: `已清理。` or `无需清理。` On partial failure: `（部分未能清理，请手动处理）`

## Execution Summary

Print a concise summary:

```
## 执行摘要
- 任务: X 完成 / Y 总计
- 新建文件: [列表]
- 修改文件: [列表]
- 🧹 资源清理: 已清理 | 无需清理 | （部分未能清理，请手动处理）
```

If blocked, also include:

```
## 阻塞信息
- 任务: [Task 编号和名称]
- 失败项: [失败的步骤或检查项]
- 最后错误: [简要描述]
```
