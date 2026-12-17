---
name: dbctl
description: PostgreSQL / MySQL 数据库操作 skill。提供 profile 化的多环境连接管理（dev/sit/uat/ver/prod）、写操作安全分级强制确认（CLAUDE.md 数据库强约束落地）、schema 快照与 diff、轻量 migration。覆盖查询、DDL、DML、备份恢复、创建库/schema/user 等场景。当用户提到连接数据库、跑 SQL、建表、改表、TRUNCATE、DROP、备份、迁移 schema、PG/PostgreSQL、MySQL/MariaDB、psql、慢查询、EXPLAIN 等场景时使用此 skill。即使用户没明说 dbctl，只要操作目标是 PostgreSQL 或 MySQL 实例，都应使用此 skill。
---

# dbctl — PostgreSQL / MySQL 安全操作 skill

把日常 PG/MySQL 操作从「每次手写 psql/mysql」升级为「profile 化 + 安全分级 + 强制确认」。本 skill 是 **CLAUDE.md「数据库操作规范」强约束的执行体**——所有写操作必须经过 `safety.py` 影响分析 + 用户确认 + tier 分级确认。

## 核心理念

**skill = 引导 + 必要脚本辅助**。日常查询、DDL、DML 让 Claude 直接用原生 `psql` / `mysql` CLI 完成，**不堆 CLI 命令**。脚本只承担 4 件事：

1. `profiles.py` — profile 解析与连接串生成
2. `safety.py` — 写操作风险评估与影响预估
3. `snapshot.py` — schema 快照与 diff
4. `migrate.py` — 轻量 migration 管理

## 输入参数路由

用户输入通过 `$ARGUMENTS` 传入，按以下表路由：

| 输入 | 操作 |
|---|---|
| 空 / `help` / `帮助` | 显示路由表 + 安全约束摘要 |
| `status` / `list` / `列表` | 调 `profiles.py list` — 列出所有 profile（密码隐藏） |
| `profile <name>` / `show <name>` | 调 `profiles.py show <name>` — 显示某个 profile 详情 |
| `test <name>` / `ping <name>` | 调 `profiles.py test <name>` — 连接测试 |
| `connstr <name>` | 调 `profiles.py connstr <name>` — 输出原生 CLI 可用的连接串 |
| `query <profile> <sql>` | **只读，直接执行**：`psql "$(profiles.py connstr <profile>)" -c "<sql>"` |
| `explain <profile> <sql>` | **只读**：前缀加 `EXPLAIN` 或 `EXPLAIN ANALYZE` |
| `tables <profile>` | **只读**：PG `\\dt` / MySQL `SHOW TABLES` |
| `columns <profile> <table>` | **只读**：PG `\\d+ <table>` / MySQL `DESC <table>` |
| `indexes <profile> <table>` | **只读**：PG `\\di` 或 `pg_indexes` / MySQL `SHOW INDEX FROM <table>` |
| `create database/schema/user` | **写操作流程**：safety → 用户确认 → 原生 CLI 执行 |
| `ddl <profile> <sql>` | **写操作流程**：safety → 用户确认 → 原生 CLI 执行 |
| `dml <profile> <sql>` | **写操作流程**：safety → 用户确认 → 原生 CLI 执行（DELETE 全表额外提示备份） |
| `truncate` / `drop` | **高危写操作**：safety → 备份建议 → 用户确认 → 双重确认 → 执行 |
| `snapshot take <profile>` | 调 `snapshot.py take --profile=<name>` |
| `snapshot list <profile>` | 调 `snapshot.py list --profile=<name>` |
| `snapshot diff` | 调 `snapshot.py diff --from=<file> --to=<file>` 或 `--profile-a --profile-b` |
| `migrate create/status/up/rollback` | 调 `migrate.py`（up/rollback 内置确认） |
| `backup <profile>` | **直接用原生 CLI**：`pg_dump` / `mysqldump`（参数从 profiles 拿） |
| `restore <profile> <file>` | **写操作流程**：safety → 双重确认 → 原生 CLI 执行 |

## 写操作的标准流程（强约束）

⚠️ **任何写操作（CREATE/DROP/ALTER/TRUNCATE/INSERT/UPDATE/DELETE/GRANT/RESTORE）都必须按以下流程**：

### 第 1 步：调 safety.py 分析

```bash
echo "<sql>" | uv run --directory ~/.ccb-dev/skills/dbctl/scripts python safety.py analyze --profile=<name>
```

返回 JSON 包含：`risk` / `operation` / `affected_tables` / `estimated_rows` / `rollback_available` / `rollback_hint` / `needs_backup` / `tier_warning`

### 第 2 步：向用户展示

用中文清晰地告诉用户：
- 要执行什么操作（DDL / DML / 备份恢复）
- 影响范围：哪些表 / 预估多少行 / 是否可回滚
- 回滚预案（如何恢复）
- 风险等级（low / medium / high）

### 第 3 步：根据 tier 决定确认强度

| tier | 确认方式 |
|---|---|
| `dev` | 单次确认（AskUserQuestion） |
| `sit` / `uat` / `ver` | 单次确认 |
| `prod` | **双重确认**：先 AskUserQuestion，再要求用户输入字符串 `CONFIRM <profile_name>` |

### 第 4 步：用户同意后执行

```bash
psql "$(uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr <name>)" -c "<sql>"
# 或 MySQL:
mysql "$(uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr <name>)" -e "<sql>"
```

### 第 5 步：报告结果

执行后告诉用户：影响行数、耗时、是否需要后续操作（如 ANALYZE、刷新统计信息）。

## 🚫 禁止行为（来自 CLAUDE.md 强约束）

- ❌ 自动跑 backfill 脚本（即使本地测试通过）
- ❌ 自动 TRUNCATE / DROP（即使为了"清理"）
- ❌ 自动跑 migrations SQL（CREATE TABLE 也算写操作）
- ❌ 把写操作藏在长命令链里（`cmd1 && TRUNCATE && cmd2`）偷渡
- ❌ 用 `--yes` / `--force` / `DROP IF EXISTS` 等绕过确认
- ❌ 跳过 safety.py 分析直接执行写 SQL

如果违反了，立即停止后续操作，评估影响，报告用户。

## 只读 / 无损操作（可直接执行，无需确认）

- `SELECT ...`（纯查询）
- `EXPLAIN ...`（执行计划）
- PG: `\\dt` / `\\d+` / `pg_tables` / `pg_indexes` / `pg_stat_statements`
- MySQL: `SHOW TABLES` / `DESC` / `SHOW INDEX` / `SHOW PROCESSLIST` / `information_schema.*`
- `pg_dump` / `mysqldump`（备份是只读副作用）
- `SHOW ...` / `SELECT version()` / `SELECT current_database()`

## 详细参考

按需读取以下参考文件：

- **`references/constraints.md`** — 写操作强约束的完整说明（确认分级、回滚预案、生产库保护）
- **`references/profiles.md`** — profile YAML 完整格式、多环境配置示例、密码管理策略
- **`references/operations.md`** — 原生 `psql` / `mysql` / `pg_dump` / `mysqldump` 命令速查（按场景分组）
- **`references/postgres.md`** — PostgreSQL 专属：连接参数、元数据查询、EXPLAIN 解读、常见坑
- **`references/mysql.md`** — MySQL/MariaDB 专属：同上
- **`references/design-spec.md`** — 表设计规范参考（含业务应用层 MySQL 表设计的通用字段、命名、索引规范）

## 环境

- profile 文件：`~/.dbctl/profiles.yaml`（不存在时自动用 `~/.ccb-dev/skills/dbctl/profiles/profiles.example.yaml` 提示用户初始化）
- snapshot 输出：`~/.dbctl/snapshots/`
- migration 文件：项目本地 `./migrations/`
- migration 跟踪表：`_dbctl_migrations`（建在目标库里，首次自动创建）
