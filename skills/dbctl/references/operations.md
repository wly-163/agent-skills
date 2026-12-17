# 原生 CLI 命令速查（psql / mysql / pg_dump / mysqldump）

本文档收录 PG / MySQL 日常操作最常见的 20-30 条命令，按场景分组。所有命令都配合 `profiles.py connstr` 使用：

```bash
# PG：connstr 输出 URI，直接 $(...) 替换进 psql
psql "$(uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr local-pg)" -c "SELECT 1"

# MySQL：connstr 输出 URI 或 mysql-opts
mysql "$(uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr local-mysql)" -e "SELECT 1"
# 或 mysql-opts 形式：
mysql $(uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr local-mysql --format=mysql-opts) -e "SELECT 1"
```

为了下面的示例可读，定义两个 shell 函数（可放进 `~/.zshrc` 或临时 source）：

```bash
dbctl-pg()   { psql "$(uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr "$1")" "${@:2}"; }
dbctl-my()   { mysql $(uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr "$1" --format=mysql-opts) "${@:2}"; }
dbctl-pguri()  { uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr "$1"; }
dbctl-myuri()  { uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr "$1"; }
```

下文示例用 `<profile>` 指代 profile 名（如 `local-pg` / `app-prod` / `local-mysql`）。

> 重要：所有 **写操作**（DDL / DML / TRUNCATE / DROP / RESTORE）必须先走 `safety.py` 影响分析 + 用户确认 + tier 分级确认。流程详见 [constraints.md](./constraints.md)。下文写操作章节仅在「确认通过后」给出原生 CLI 形式。

---

## 一、READ（只读，可直接执行）

包括 SELECT、EXPLAIN、元数据查询。

| 任务 | PostgreSQL | MySQL |
|---|---|---|
| 单条查询 | `dbctl-pg <profile> -c "SELECT * FROM t LIMIT 10"` | `dbctl-my <profile> -e "SELECT * FROM t LIMIT 10"` |
| 执行计划 | `dbctl-pg <profile> -c "EXPLAIN SELECT * FROM t WHERE id=1"` | `dbctl-my <profile> -e "EXPLAIN SELECT * FROM t WHERE id=1"` |
| 执行计划 + 实际执行 | `dbctl-pg <profile> -c "EXPLAIN ANALYZE SELECT ..."` | `dbctl-my <profile> -e "EXPLAIN ANALYZE SELECT ..."` (8.0+) |
| 列出所有表 | `dbctl-pg <profile> -c "\dt"` | `dbctl-my <profile> -e "SHOW TABLES"` |
| 表结构 | `dbctl-pg <profile> -c "\d+ <table>"` | `dbctl-my <profile> -e "DESC <table>"` |
| 索引 | `dbctl-pg <profile> -c "SELECT indexname, indexdef FROM pg_indexes WHERE tablename='<table>';"` | `dbctl-my <profile> -e "SHOW INDEX FROM <table>"` |
| 列出库 | `dbctl-pg <profile> -c "\l"` | `dbctl-my <profile> -e "SHOW DATABASES"` |
| 版本 | `dbctl-pg <profile> -c "SELECT version();"` | `dbctl-my <profile> -e "SELECT version();"` |
| 当前库 | `dbctl-pg <profile> -c "SELECT current_database();"` | `dbctl-my <profile> -e "SELECT database();"` |
| 当前用户 | `dbctl-pg <profile> -c "SELECT current_user;"` | `dbctl-my <profile> -e "SELECT current_user();"` |
| 活跃连接 | `dbctl-pg <profile> -c "SELECT pid, state, query FROM pg_stat_activity WHERE state IS NOT NULL;"` | `dbctl-my <profile> -e "SHOW PROCESSLIST"` |
| 慢查询（PG） | `dbctl-pg <profile> -c "SELECT query, calls, total_exec_time, mean_exec_time FROM pg_stat_statements ORDER BY mean_exec_time DESC LIMIT 10;"` （需 `pg_stat_statements` 扩展） | `dbctl-my <profile> -e "SELECT * FROM performance_schema.events_statements_summary_by_digest ORDER BY AVG_TIMER_WAIT DESC LIMIT 10;"` |
| 表大小 | `dbctl-pg <profile> -c "SELECT relname, pg_size_pretty(pg_total_relation_size(relid)) FROM pg_catalog.pg_statio_user_tables ORDER BY pg_total_relation_size(relid) DESC LIMIT 10;"` | `dbctl-my <profile> -e "SELECT table_name, ROUND(((data_length+index_length)/1024/1024),2) AS mb FROM information_schema.tables WHERE table_schema=DATABASE() ORDER BY (data_length+index_length) DESC LIMIT 10;"` |
| 从文件执行 SQL | `dbctl-pg <profile> -f query.sql` | `dbctl-my <profile> < query.sql` |

---

## 二、WRITE（DDL / DML，必须先走 safety.py）

> 流程：1) `echo "<sql>" | ... safety.py analyze --profile=<profile>` → 2) 展示影响 + 等用户确认（prod 还要输入 `CONFIRM <profile>`） → 3) 用下面的原生 CLI 执行 → 4) 报告影响行数 / 耗时。

| 任务 | PostgreSQL | MySQL |
|---|---|---|
| 建库 | `dbctl-pg <profile> -c "CREATE DATABASE newdb;"` | `dbctl-my <profile> -e "CREATE DATABASE newdb;"` |
| 建表 | `dbctl-pg <profile> -c "CREATE TABLE t (id BIGSERIAL PRIMARY KEY, name TEXT NOT NULL);"` | `dbctl-my <profile> -e "CREATE TABLE t (id BIGINT AUTO_INCREMENT PRIMARY KEY, name VARCHAR(255) NOT NULL);"` |
| 加列 | `dbctl-pg <profile> -c "ALTER TABLE t ADD COLUMN email TEXT;"` | `dbctl-my <profile> -e "ALTER TABLE t ADD COLUMN email VARCHAR(255);"` |
| 加索引 | `dbctl-pg <profile> -c "CREATE INDEX idx_t_email ON t(email);"` | `dbctl-my <profile> -e "CREATE INDEX idx_t_email ON t(email);"` |
| 插入单行 | `dbctl-pg <profile> -c "INSERT INTO t(name) VALUES ('a') RETURNING id;"` | `dbctl-my <profile> -e "INSERT INTO t(name) VALUES ('a');"` |
| 更新（带 WHERE） | `dbctl-pg <profile> -c "UPDATE t SET name='b' WHERE id=1;"` | `dbctl-my <profile> -e "UPDATE t SET name='b' WHERE id=1;"` |
| 删除（带 WHERE） | `dbctl-pg <profile> -c "DELETE FROM t WHERE id=1;"` | `dbctl-my <profile> -e "DELETE FROM t WHERE id=1;"` |
| 改列类型 | `dbctl-pg <profile> -c "ALTER TABLE t ALTER COLUMN name TYPE VARCHAR(255);"` | `dbctl-my <profile> -e "ALTER TABLE t MODIFY COLUMN name VARCHAR(255);"` |
| 删列 | `dbctl-pg <profile> -c "ALTER TABLE t DROP COLUMN email;"` | `dbctl-my <profile> -e "ALTER TABLE t DROP COLUMN email;"` |
| 删索引 | `dbctl-pg <profile> -c "DROP INDEX idx_t_email;"` | `dbctl-my <profile> -e "DROP INDEX idx_t_email ON t;"` |

高危写操作（TRUNCATE / DROP）：

| 任务 | PostgreSQL | MySQL |
|---|---|---|
| 清空表 | `dbctl-pg <profile> -c "TRUNCATE TABLE t;"` （可选 `RESTART IDENTITY CASCADE`） | `dbctl-my <profile> -e "TRUNCATE TABLE t;"` |
| 删表 | `dbctl-pg <profile> -c "DROP TABLE t;"` | `dbctl-my <profile> -e "DROP TABLE t;"` |
| 删库 | `dbctl-pg <profile> -c "DROP DATABASE newdb;"` | `dbctl-my <profile> -e "DROP DATABASE newdb;"` |

> 上述高危操作：**prod tier = 三重确认 + 必须先备份**；非 prod = 单次确认 + 强烈建议先备份。

---

## 三、BACKUP（pg_dump / mysqldump，无损可直接执行）

| 任务 | PostgreSQL | MySQL |
|---|---|---|
| 全库 schema + 数据 | `pg_dump "$(dbctl-pguri <profile>)" -F c -f backup.dump` | `mysqldump "$(dbctl-myuri <profile>)" --single-transaction --routines --triggers > backup.sql` |
| 仅 schema | `pg_dump "$(dbctl-pguri <profile>)" --schema-only -f schema.sql` | `mysqldump "$(dbctl-myuri <profile>)" --no-data > schema.sql` |
| 仅数据 | `pg_dump "$(dbctl-pguri <profile>)" --data-only -f data.sql` | `mysqldump "$(dbctl-myuri <profile>)" --no-create-info --single-transaction > data.sql` |
| 单表 | `pg_dump "$(dbctl-pguri <profile>)" -t mytable -F c -f table.dump` | `mysqldump "$(dbctl-myuri <profile>)" mytable > table.sql` |
| 自定义压缩格式（推荐 PG） | `pg_dump "$(dbctl-pguri <profile>)" -F c -Z 9 -f backup.dump.gz` | `mysqldump "$(dbctl-myuri <profile>)" --single-transaction \| gzip > backup.sql.gz` |

说明：
- PG `-F c` = custom format，配合 `pg_restore` 可选择性恢复单表，是生产备份的首选。
- MySQL `--single-transaction` 对 InnoDB 一致性快照（不锁表）；`--routines` / `--triggers` 包含存储过程和触发器。
- MySQL profile 若 `database: null`，dump 时必须显式指定库名：`mysqldump --host=... --user=... <db_name>`。

---

## 四、RESTORE（pg_restore / mysql < file，写操作必须双重确认）

> 恢复会覆盖现有数据。**任何 tier 的 RESTORE 都必须双重确认**（见 constraints.md §2.3）。

| 任务 | PostgreSQL | MySQL |
|---|---|---|
| 从 custom 格式恢复 | `pg_restore "$(dbctl-pguri <profile>)" -d <dbname> -c backup.dump` | — |
| 从纯 SQL 恢复 | `psql "$(dbctl-pguri <profile>)" -f backup.sql` | `mysql "$(dbctl-myuri <profile>)" < backup.sql` |
| 仅恢复单表（custom 格式） | `pg_restore "$(dbctl-pguri <profile>)" -d <dbname> -t mytable backup.dump` | （需要先从 dump 文件提取对应 `INSERT` 段，或重新 dump 单表） |
| 列出备份内容（不解压） | `pg_restore -l backup.dump` | `gzip -dc backup.sql.gz \| head -100` |

说明：
- PG `pg_restore -c` = 先 drop 再 create（`--clean`），适合完整恢复；不加 `-c` 则只追加。
- 恢复前强烈建议先 `dbctl backup <profile>` 再备份一份当前状态。

---

## 五、MIGRATION（轻量 up/down 管理）

Migration 由 `migrate.py` 负责文件生成、版本记录、应用 / 回滚，原生 CLI 只在文件已生成后被 `migrate.py` 内部调用。日常不需要直接手敲 psql/mysql 跑迁移。

详见 migrate.py 文档与 SKILL.md 的 `migrate create/status/up/rollback` 路由项。常见入口：

```bash
uv run --directory ~/.ccb-dev/skills/dbctl/scripts python migrate.py create --profile=<profile> "add user email column"
uv run --directory ~/.ccb-dev/skills/dbctl/scripts python migrate.py status --profile=<profile>
uv run --directory ~/.ccb-dev/skills/dbctl/scripts python migrate.py up --profile=<profile>
uv run --directory ~/.ccb-dev/skills/dbctl/scripts python migrate.py rollback --profile=<profile>
```

`up` / `rollback` 内置确认：执行前展示 SQL 内容并要求用户同意。

---

## 六、命令组合 tips

### 6.1 用 PG env 形式跑长会话

```bash
# 一次性 export，后续多条 psql 不用每次 connstr
eval "$(uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr local-pg --format=env)"
psql -c "SELECT 1;"
psql -c "\dt"
```

### 6.2 跨 profile 比较 schema

配合 `snapshot.py`：

```bash
uv run --directory ~/.ccb-dev/skills/dbctl/scripts python snapshot.py diff --profile-a=dev-pg --profile-b=sit-pg
```

### 6.3 把结果导成 CSV

```bash
dbctl-pg <profile> -c "COPY (SELECT * FROM t) TO STDOUT WITH CSV HEADER" > out.csv
dbctl-my <profile> -e "SELECT * FROM t" --batch --raw > out.tsv
```

---

## 七、命令数量约束

本文件仅收录最常见的 ~25 条命令。更专项的内容：

- PG 专属：连接参数细节、`\x` 扩展显示、`pg_stat_statements` 解读、常见坑 → [postgres.md](./postgres.md)
- MySQL 专属：`information_schema` 常用查询、`SHOW ENGINE INNODB STATUS`、字符集陷阱 → [mysql.md](./mysql.md)
- 表设计规范：字段命名、通用列、索引规则 → [design-spec.md](./design-spec.md)

写操作的安全约束、确认分级、回滚预案 → [constraints.md](./constraints.md)。
