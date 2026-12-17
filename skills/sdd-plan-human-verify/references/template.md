# Acceptance Checklist Template

````markdown
# 功能名称 人工验收清单

**生成时间:** YYYY-MM-DD HH:mm
**关联计划:** spec-plan.md 路径
**关联设计:** spec-design.md 路径

---

## 验收前准备

### 环境要求
- [ ] [AUTO] 检查运行时版本: `command`
- [ ] [AUTO] 编译项目: `command`
- [ ] [AUTO/SERVICE] 启动服务: `command` (port: NNNN)
- [ ] [MANUAL] 手动准备项说明

### 测试数据准备
- [ ] 具体测试数据

---

## 验收项目

### 场景 1：场景名称

#### - [ ] 1.1 验收项名称
- **来源:** spec-plan.md Task N / spec-design.md §section
- **目的:** 确认具体业务行为
- **操作步骤:**
  1. [A] `command` → 期望包含: expected substring
  2. [H] 打开 URL，查看观察点 → 是/否
---

## 验收后清理

- [ ] [AUTO] 终止后台服务 [服务名]: `kill $PID` (对应准备阶段启动的服务，PID 在执行时填入)

---

## 验收结果汇总

| 场景 | 序号 | 验收项 | [A] | [H] | 结果 |
|------|------|--------|-----|-----|------|
| 场景 1 | 1.1 | 名称 | N | M | ⬜ |

**验收结论:** ⬜ 全部通过 / ⬜ 存在问题
````
