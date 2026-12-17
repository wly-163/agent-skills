# 数据库操作强约束（dbctl 核心安全策略）

> 来源：项目 CLAUDE.md「数据库操作规范（强约束）」章节
> 落地：dbctl skill 通过 `safety.py` 风险分析 + tier 分级确认 + 脚本 dry-run 默认实现

## 一、核心原则

**所有数据库相关写操作必须经人工确认**，不得自动执行。即使 goal auto-continue / ultracode workflow 要求继续推进，也必须停下来等用户明确同意。

## 二、操作分级与确认强度

### 2.1 强制人工确认的写操作

| 操作类型 | 示例 SQL | dev / sit / uat / ver | prod |
|---|---|---|---|
| 清空表 | `TRUNCATE TABLE ...` / `TRUNCATE ... RESTART IDENTITY CASCADE` | 备份 + 单次确认 | **备份 + 三重确认** |
| 删除行 | `DELETE FROM ...`（含批量删除）| 单次确认 | **双重确认** |
| 删表 / 删库 | `DROP TABLE ...` / `DROP DATABASE ...` | 备份 + 单次确认 | **备份 + 三重确认** |
| 删列 / 改列 | `ALTER TABLE ... DROP COLUMN ...` / `ALTER COLUMN ...` | 单次确认 | **双重确认** |
| 删索引 / 删约束 | `DROP INDEX ...` / `ALTER TABLE ... DROP CONSTRAINT ...` | 单次确认 | **双重确认** |
| 批量写入 / 回填 | `INSERT INTO ... SELECT ...`（含 backfill） | 单次确认 | **双重确认** |
| 建库 / 建表 / 建索引 | `CREATE DATABASE ...` / `CREATE TABLE ...` / `CREATE INDEX ...` | 单次确认 | **双重确认** |
| schema 变更 | `ALTER TABLE ... ADD COLUMN ...` 等 DDL | 单次确认 | **双重确认** |
| role / 权限变更 | `CREATE ROLE ...` / `GRANT ...` / `REVOKE ...` | 单次确认 | **双重确认** |

### 2.2 只读 / 无损操作（可直接执行）

- `SELECT ...`（纯查询）
- `EXPLAIN ...` / `EXPLAIN ANALYZE ...`（执行计划）
- PG: `\dt` / `\d+` / `pg_tables` / `pg_indexes` / `pg_stat_statements`
- MySQL: `SHOW TABLES` / `DESC` / `SHOW INDEX` / `SHOW PROCESSLIST` / `information_schema.*`
- `pg_dump` / `mysqldump`（备份是只读副作用）
- `SHOW ...` / `SELECT version()` / `SELECT current_database()`

### 2.3 确认方式定义

| 确认级别 | 触发条件 | 实现方式 |
|---|---|---|
| **自动执行** | 只读操作 / 备份类 | 无需用户介入 |
| **单次确认** | dev tier 写操作 / sit-uat-ver 写操作 / 非破坏性 DDL | AskUserQuestion 一次 |
| **双重确认** | **所有 prod tier 写操作** / 任何 tier 的 RESTORE | AskUserQuestion + 要求用户输入字符串 `CONFIRM <profile_name>` |
| **三重确认** | **prod tier** 的 TRUNCATE / DROP / DELETE 全表 | 双重 + 提示「此操作不可逆，请确认有可用备份」 |

## 三、执行流程（写死）

任何写操作的标准流程：

1. **不自动执行**：即使 goal 要求继续、workflow 编排、auto-continue 触发，遇到写操作必须**先停下来**
2. **调 safety.py 分析**：
   ```bash
   echo "<sql>" | uv run --directory ~/.ccb-dev/skills/dbctl/scripts python safety.py analyze --profile=<name>
   ```
3. **说明意图**：告诉用户要执行什么操作、影响范围（哪些表 / 多少行 / 是否可回滚）、回滚预案
4. **等用户明确同意**：用 AskUserQuestion；用户说"执行"/"可以"/"同意"才跑；说"不要"/"取消"/"先别"就停
5. **生产库双重确认**：tier=prod 的写操作，**额外要求用户输入 `CONFIRM <profile_name>` 字符串**
6. **执行后报告**：影响行数、耗时、后续操作（如 ANALYZE）

## 四、回滚预案（破坏性操作前必给）

破坏性操作（TRUNCATE / DROP / DELETE 全表 / 批量 UPDATE）执行前，**必须告诉用户回滚方案**：

| 场景 | 回滚方案 |
|---|---|
| TRUNCATE | 先 `dbctl snapshot take <profile>` 或 `dbctl backup <profile>` → 「数据可通过 backup/snapshot_xxx.sql 恢复」 |
| DROP TABLE | 同上 → 「表结构 + 数据可通过 backup 恢复」 |
| DELETE / UPDATE 全表 | 先 backup → 「可通过 backup 恢复到操作前状态」 |
| ALTER TABLE DROP COLUMN | 提示「该列数据将永久丢失，PG 14+ 可用 `ALTER TABLE ... ADD COLUMN ...` 恢复结构但数据不可恢复」 |
| DROP DATABASE | 提示「整个库将不可恢复，必须先 pg_dump 全量备份」 |

safety.py 会自动检测并返回 `rollback_hint` 字段。

## 五、禁止行为

- ❌ 自动跑 backfill 脚本（即使本地测试通过）
- ❌ 自动 TRUNCATE / DROP（即使为了"清理"）
- ❌ 自动跑 migrations SQL（CREATE TABLE 也算写操作）
- ❌ 把写操作藏在长命令链里（`cmd1 && TRUNCATE && cmd2`）偷渡
- ❌ 用 `--yes` / `--force` / `DROP IF EXISTS` 等绕过确认
- ❌ 在 prod tier 上跳过双重确认

## 六、违反后的补救

若违反此规范自动执行了写操作，应立即：
1. 停止后续操作
2. 评估影响（哪些数据被删/改）
3. 报告用户 + 提供恢复方案（从备份 / backfill / git 历史恢复）
4. 等用户指示

## 七、profile tier 与确认强度的对应（速查）

| profile tier | 用途 | 写操作确认 |
|---|---|---|
| `dev` | 本地开发、CI 测试库 | 单次确认 |
| `sit` | 系统集成测试 | 单次确认 |
| `uat` | 用户验收 | 单次确认 |
| `ver` | 验证环境 | 单次确认 |
| `prod` | **生产环境** | **双重确认** + 破坏性操作三重确认 |

profile 配置见 `references/profiles.md`。
