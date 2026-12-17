# Design Doc Template

The design doc is written in **Chinese**. The "方案设计" section has no fixed sub-sections — organize dynamically based on the feature's needs (e.g., architecture, API design, data model, user scenarios, interaction flow, etc.).

Use this template as the skeleton:

```markdown
# Feature: YYYYMMDD_FNNN - topic

## 需求背景
描述当前的问题或动机，为什么需要这个 feature。

## 目标
- 核心目标 1
- 核心目标 2

## 方案设计
（根据需求项目情况，动态增加子章节，如架构设计、接口设计、数据模型、用户场景与交互流程等）

> 在适合的章节中插入设计配图：`![描述](./images/NN-type.png)`

## 实现要点
关键技术决策、难点、依赖。

## 约束一致性
说明本方案与 spec/global/constraints.md 和 spec/global/architecture.md 中架构约束的一致性。
如有新增/变更约束或架构偏离，在此标注并说明理由。
（如 spec/global/ 不存在则省略此章节）

## 验收标准
- [ ] 标准 1
- [ ] 标准 2
```
