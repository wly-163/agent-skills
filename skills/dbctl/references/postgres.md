# PostgreSQL 速查（dbctl references）

> dbctl skill 的 PG 专属参考。配合 `profiles.py connstr <name>` 拿到连接串后，直接用原生 `psql` / `pg_dump` 操作。

## 1. 连接

### 通过 dbctl profile 拼 psql 命令

```bash
# profiles.py connstr 输出可直接插入 psql 的连接串
psql "$(uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr local-pg)"

# 跑一条 SQL
psql "$(uv run ... python profiles.py connstr local-pg)" -c "SELECT count(*) FROM users;"

# 从文件执行
psql "$(uv run ... python profiles.py connstr local-pg)" -f /path/to/script.sql
```

### 环境变量形式（脚本 / cron 推荐）

```bash
export PGHOST=localhost PGPORT=5432 PGUSER=myuser PGDATABASE=my_app_db
# 不在命令行写密码：用 ~/.pgpass 或 PGPASSWORD
# ~/.pgpass 格式：  hostname:port:database:username:password
#   chmod 600 ~/.pgpass
psql -c "SELECT current_database();"
```

| 变量 | 说明 |
|---|---|
| `PGHOST` / `PGPORT` | 主机 / 端口 |
| `PGUSER` / `PGPASSWORD` | 账号 / 密码（推荐用 ~/.pgpass 替代 PGPASSWORD） |
| `PGDATABASE` | 默认数据库 |
| `PGSSLMODE` | `disable` / `allow` / `prefer`（默认）/ `require` / `verify-ca` / `verify-full` |
| `PGCONNECT_TIMEOUT` | 连接超时秒数 |

> 生产环境推荐 `PGSSLMODE=require` 起步，敏感数据用 `verify-full`。

### 常用 psql 启动参数

```bash
psql -h ... -U ... -d ... -W      # -W 强制提示输入密码（交互）
psql -X                           # 不读 ~/.psqlrc（干净环境）
psql -v ON_ERROR_STOP=1           # SQL 报错立即退出（脚本必加）
psql -A -t -F','                  # unaligned、无表头、逗号分隔（CSV-ish）
psql -P pager=off                 # 关分页
```

## 2. 元数据查询（日常高频）

### psql 反斜杠命令

| 命令 | 作用 |
|---|---|
| `\dt [pattern]` | 列出表（仅当前 schema） |
| `\dt *.*` | 列出所有 schema 的表 |
| `\d+ <table>` | 表结构 + 列 + 索引 + 约束（最常用） |
| `\di [pattern]` | 索引列表 |
| `\df+ [pattern]` | 函数详情 |
| `\dv` | 视图 |
| `\ds` | 序列 |
| `\l+` | 所有数据库 + 大小 |
| `\dn+` | schema 列表 + 大小 |
| `\du` | 角色 / 用户 |
| `\dx` | 已安装扩展 |
| `\db+` | 表空间 |
| `\conninfo` | 当前连接信息 |
| `\x` | 切换 Expanded 显示（竖排，宽表友好） |
| `\timing` | 切换 SQL 执行耗时显示 |
| `\i <file>` | 执行 SQL 文件 |
| `\copy ...` | 客户端侧 COPY（不走服务端文件权限） |
| `\e` | 用 $EDITOR 编辑上一条 SQL |
| `\?` | 所有反斜杠命令 |
| `\h <SQL>` | SQL 命令帮助 |

### 系统目录查询（更灵活，可在程序里用）

```sql
-- 所有用户表
SELECT schemaname, tablename, tableowner
FROM pg_tables
WHERE schemaname NOT IN ('pg_catalog', 'information_schema')
ORDER BY schemaname, tablename;

-- 某表的所有索引（含定义）
SELECT indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public' AND tablename = 'users';

-- 某表的列详情（比 \d+ 更适合程序解析）
SELECT column_name, data_type, is_nullable, column_default, ordinal_position
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'users'
ORDER BY ordinal_position;

-- 所有约束（PK / FK / UNIQUE / CHECK）
SELECT conname, contype, conrelid::regclass AS table_name,
       pg_get_constraintdef(oid) AS definition
FROM pg_constraint
WHERE conrelid = 'public.users'::regclass;

-- 外键反向：谁引用了我
SELECT conname, conrelid::regclass AS referencing_table
FROM pg_constraint
WHERE confrelid = 'public.users'::regclass;

-- 表大小（含索引）
SELECT relname,
       pg_size_pretty(pg_total_relation_size(oid)) AS total,
       pg_size_pretty(pg_relation_size(oid))       AS table_only,
       pg_size_pretty(pg_indexes_size(oid))        AS indexes
FROM pg_class
WHERE relkind = 'r' AND relname NOT LIKE 'pg_%'
ORDER BY pg_total_relation_size(oid) DESC LIMIT 20;

-- 活跃连接
SELECT pid, usename, datname, state, wait_event_type, wait_event,
       now() - query_start AS query_duration,
       substring(query, 1, 80) AS query_preview
FROM pg_stat_activity
WHERE state <> 'idle'
ORDER BY query_duration DESC NULLS LAST;

-- 锁等待链
SELECT blocked.pid     AS blocked_pid,
       blocked.query   AS blocked_query,
       blocking.pid    AS blocking_pid,
       blocking.query  AS blocking_query
FROM pg_stat_activity blocked
JOIN pg_stat_activity blocking
  ON blocking.pid = ANY (pg_blocking_pids(blocked.pid));
```

### pg_stat_statements（慢查询 Top）

> 需启用扩展：`CREATE EXTENSION IF NOT EXISTS pg_stat_statements;`，并在 `shared_preload_libraries` 里加载。

```sql
-- 平均耗时 Top 10
SELECT query,
       calls,
       round(mean_exec_time::numeric, 2)   AS mean_ms,
       round(total_exec_time::numeric, 2)  AS total_ms,
       rows
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 10;

-- 总耗时 Top（按 total_exec_time 排）
-- 把 mean_exec_time 换成 total_exec_time 即可
```

## 3. EXPLAIN 解读

### 三个层级

```sql
EXPLAIN             <sql>;   -- 只看计划，不执行
EXPLAIN ANALYZE     <sql>;   -- 执行并显示实际耗时/行数（DML 会真的改数据！）
EXPLAIN (ANALYZE, BUFFERS) <sql>;   -- 额外显示 buffer 命中（命中率诊断）
```

> 注意：`EXPLAIN ANALYZE` 会真的执行 INSERT/UPDATE/DELETE。在 prod 上分析 DML 时，包在事务里并 ROLLBACK：
> ```sql
> BEGIN;
> EXPLAIN ANALYZE UPDATE ... ;
> ROLLBACK;
> ```

### 计划节点速读

| 节点 | 含义 | 关注点 |
|---|---|---|
| **Seq Scan** | 全表扫描 | 大表上出现 → 通常缺索引或索引不可用 |
| **Index Scan** | 普通索引扫描 | 回表成本；返回大量行时反而不如 Seq Scan |
| **Index Only Scan** | 覆盖索引 | 最优，无需回表（visibility map 决定能否用） |
| **Bitmap Heap Scan** | 先 bitmap 收集再回表 | 介于 index / seq 之间，适合返回中等行数 |
| **Nested Loop** | 嵌套循环 join | 内表必须有索引；小表 × 小表 或 大表 × 索引扫描时 OK |
| **Hash Join** | 哈希 join | 等值连接最优；需内存建 hash 表 |
| **Merge Join** | 归并 join | 两边都已排序时高效（罕见，多见于有序索引） |
| **Sort** | 显式排序 | 用于 ORDER BY / merge join / distinct；大内存不够会落盘 |
| **HashAggregate** | 哈希聚合 | GROUP BY / DISTINCT；行数巨大时可能 spill |
| **Materialize** | 物化子查询 | Nested Loop 内表常被物化 |

### 红旗（看到就要警觉）

- **Seq Scan on 大表**：百万级以上表的 Seq Scan，几乎总是该加索引。
- **rows=巨大**（实际行数远大于预估）：统计信息过期 → `ANALYZE <table>;`
- **Filter (rows removed by filter: 巨大)**：扫了很多行才过滤出几行 → 该把过滤条件做进索引。
- **Nested Loop + 内表 Seq Scan**：经典索引缺失场景。
- **Sort Method: external merge Disk**：`work_mem` 不够，落盘了 → 调大 `work_mem` 或加索引避免排序。
- **Rows looped N 倍**：loops 很大时，单次成本低但累计成本高，要看 actual time 总和。
- **Buffers: shared read=巨大**：很多块是从磁盘读的（cold），shared hit 比例低 → RAM / cache 问题。

### 一个例子

```
Hash Join  (cost=... actual time=120.5..1240.3 rows=8500 loops=1)
  Hash Cond: (o.user_id = u.id)
  ->  Seq Scan on orders o  (cost=0.00..1000.0 rows=1000000 ...)
       Filter: (status = 'paid')   -- rows removed by filter: 990000
  ->  Hash  (...)
       ->  Index Scan using users_pkey on users u  (...)
```

读法：orders 表走了全表扫，扫了 100 万行才筛出 1 万 paid 行——红旗。给 `orders(status, user_id)` 建复合索引后，Seq Scan 会变成 Index Scan。

## 4. 常见坑

### 4.1 NULL 比较

```sql
-- 三值逻辑：NULL != x 的结果是 NULL，不是 TRUE
SELECT count(*) FROM users WHERE email != 'a@b.com';
-- 不会包含 email IS NULL 的行！

-- 正确写法
SELECT count(*) FROM users WHERE email IS DISTINCT FROM 'a@b.com';

-- NOT IN 的死亡陷阱
SELECT * FROM users WHERE id NOT IN (SELECT user_id FROM orders);
-- 如果 orders.user_id 有 NULL，整个查询返回空！
-- 用 NOT EXISTS 替代
SELECT * FROM users u
WHERE NOT EXISTS (SELECT 1 FROM orders o WHERE o.user_id = u.id);
```

### 4.2 外键动作

| 子表 FK 定义 | 父行被删 / 改时 |
|---|---|
| `ON DELETE RESTRICT`（默认行为之一）| 阻止删除（报错） |
| `ON DELETE NO ACTION`（默认）| 同 RESTRICT，但检查延迟到事务结尾 |
| `ON DELETE CASCADE` | 级联删除子行 |
| `ON DELETE SET NULL` | 子行 FK 列置 NULL（列必须可空） |
| `ON DELETE SET DEFAULT` | 子行 FK 列置默认值 |

> 经典坑：默认是 NO ACTION，删父行时报 `violates foreign key constraint`。要么先删子，要么改成 CASCADE。

### 4.3 序列漂移（Sequence drift）

```sql
-- 导入数据后，SERIAL 列的序列可能落后于 max(id)，下次 INSERT 会冲突
SELECT setval(
  pg_get_serial_sequence('users', 'id'),
  COALESCE((SELECT max(id) FROM users), 0) + 1,
  false   -- false = 下一个 nextval 是 setval 值（即 max+1）
);

-- 检查所有序列当前值
SELECT schemaname, relname AS table, nspname AS seq_schema, relname AS seq
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relkind = 'S';
```

### 4.4 Autovacuum / 表膨胀

```sql
-- 表的 dead tuples（待回收）
SELECT relname, n_live_tup, n_dead_tup,
       round(n_dead_tup::numeric / NULLIF(n_live_tup, 0), 2) AS dead_ratio,
       last_autovacuum, last_vacuum
FROM pg_stat_user_tables
WHERE n_dead_tup > 10000
ORDER BY n_dead_tup DESC;

-- 膨胀严重时手动 vacuum（不锁表）
VACUUM (VERBOSE, ANALYZE) users;

-- 极端情况（会锁表，prod 慎用）
VACUUM FULL users;
```

### 4.5 idle in transaction

```sql
-- 找出长时间"事务中但空闲"的连接（占用连接、阻碍 vacuum）
SELECT pid, usename, application_name,
       now() - xact_start     AS xact_duration,
       now() - query_start    AS query_duration,
       state, wait_event
FROM pg_stat_activity
WHERE state = 'idle in transaction'
ORDER BY xact_duration DESC;

-- 超过阈值的可以手动 kill（谨慎！）
SELECT pg_terminate_backend(<pid>);
```

## 5. pg_dump / pg_restore

> 所有命令的连接参数都从 profile 来，密码走 `PGPASSWORD` 或 `~/.pgpass`。

```bash
# 只导 schema（dbctl snapshot 用的就是这个）
pg_dump --schema-only --no-owner --no-privileges -h ... -U ... dbname > schema.sql

# 只导数据
pg_dump --data-only --no-owner --disable-triggers -h ... dbname > data.sql

# 全量（schema + data）
pg_dump --no-owner -h ... -U ... dbname > full.sql

# 只导某张表
pg_dump -t users --no-owner dbname > users.sql

# 只导某张表的部分数据（--where 在 pg_dump 不直接支持，需要中间视图或
# 用 COPY 查询；这里是常见的变通：用 query 导出）
psql -c "\copy (SELECT * FROM users WHERE created_at > '2026-01-01') TO '/tmp/u.csv' CSV HEADER"

# 自定义压缩格式（推荐用于备份，支持并行恢复 / 选择性恢复）
pg_dump -Fc --no-owner -f backup.dump dbname

# 恢复（自定义格式用 pg_restore）
pg_restore --no-owner --dbname=target_db -j 4 backup.dump
# 只恢复某张表
pg_restore -t users --dbname=target_db backup.dump
```

### dbctl snapshot 等价命令

```bash
# 等价于：snapshot.py take --profile=local-pg
pg_dump --schema-only --no-owner --no-privileges \
  -h localhost -U myuser my_app_db \
  > ~/.dbctl/snapshots/local-pg_$(date +%Y%m%d_%H%M%S).sql
```

## 6. 索引类型选型

| 类型 | 适用场景 | 例子 |
|---|---|---|
| **B-tree**（默认） | 等值、范围、排序、`LIKE 'foo%'`（前缀） | `CREATE INDEX ON users(email);` |
| **GIN** | JSONB、数组、全文检索、trigram（`pg_trgm`）| `CREATE INDEX ON docs USING gin(body gin_trgm_ops);` |
| **GiST** | 几何、范围、近邻（KNN）、排除约束 | `CREATE INDEX ON events USING gist(location);` |
| **BRIN** | 巨大且物理有序的表（时间序列），块级范围索引，体积极小 | `CREATE INDEX ON logs USING brin(created_at);` |
| **HASH** | 仅等值（PG 10+ 才 WAL 安全）| 极少用，B-tree 通常更好 |

### 常用索引技巧

```sql
-- 部分索引（只索引满足条件的行，省空间）
CREATE INDEX orders_paid_idx ON orders(created_at) WHERE status = 'paid';

-- 表达式索引（函数索引）
CREATE INDEX users_lower_email_idx ON users(lower(email));

-- 覆盖索引（INCLUDE 列让 Index Only Scan 成为可能）
CREATE INDEX users_email_idx ON users(email) INCLUDE (id, name);

-- 复合索引列顺序：等值在前，范围在后
CREATE INDEX orders_status_created_idx ON orders(status, created_at);

-- CONCURRENTLY 不锁表（生产环境加索引必用，但耗时更长）
CREATE INDEX CONCURRENTLY users_email_idx ON users(email);

-- 检查索引是否被使用
SELECT indexrelname, idx_scan, idx_tup_read, idx_tup_fetch
FROM pg_stat_user_indexes
WHERE relname = 'users';

-- 删除未使用的索引（减少写入开销）
DROP INDEX CONCURRENTLY users_unused_idx;
```

## 7. psql 元命令速记

```
\x              # 切换竖排显示（宽表救命）
\timing         # 显示每条 SQL 耗时
\i file.sql     # 执行文件
\copy ...       # 客户端 COPY（绕过服务端文件权限）
\e              # 编辑上一条 SQL
\ef [fn]        # 编辑函数定义
\watch 5        # 每 5 秒重跑上一条 SQL（监控用）
\set NAME val   # 设置 psql 变量
\echo :NAME     # 输出变量
\pset format csv  # 输出 CSV
\?              # 反斜杠命令帮助
\h SQL          # SQL 语法帮助
\q              # 退出
```

## 8. 事务 / 隔离级别（高频记错）

```sql
-- 默认隔离级别是 READ COMMITTED
SHOW transaction_isolation;

-- 改隔离级别（事务内）
BEGIN ISOLATION LEVEL REPEATABLE READ;
-- 或 SERIALIZABLE
COMMIT;

-- 设置锁超时（防止被锁卡死）
SET lock_timeout = '5s';

-- 设置语句超时
SET statement_timeout = '30s';

-- 行级锁提示（SELECT ... FOR UPDATE 系列）
SELECT * FROM orders WHERE id = 1 FOR UPDATE;        -- 加写锁
SELECT * FROM orders WHERE id = 1 FOR SHARE;         -- 加读锁
SELECT * FROM orders WHERE id = 1 FOR UPDATE SKIP LOCKED;  -- 跳过被锁行（队列模式）
SELECT * FROM orders WHERE id = 1 FOR UPDATE NOWAIT; -- 不等待，立即报错
```

## 9. 与 MySQL 对照（快速切换脑回路）

| 主题 | PostgreSQL | MySQL (InnoDB) |
|---|---|---|
| 默认隔离级别 | READ COMMITTED | REPEATABLE READ |
| MVCC 实现 | 多版本 + vacuum 回收 | undo log + purge |
| 索引组织 | 堆表（索引指向行 ctid） | 聚集索引（数据存主键索引叶子） |
| 二级索引查找 | 直接拿 ctid 回表 | 二级索引存主键值，再查主键索引 |
| 自增列 | `SERIAL` / `IDENTITY`（序列） | `AUTO_INCREMENT`（表级计数器） |
| 字符串大小写 | 默认**区分**大小写 | 默认 `utf8mb4_unicode_ci` **不区分** |
| 字符集 | 服务端统一（UTF8） | 列级 / 表级（utf8mb4 推荐） |
| UPSERT | `INSERT ... ON CONFLICT (...) DO ...` | `INSERT ... ON DUPLICATE KEY UPDATE` |
| 查看执行计划 | `EXPLAIN ANALYZE`（树状） | `EXPLAIN`（行式，需手动 ANALYZE 才有行数） |
| 慢查询 | `pg_stat_statements` | `performance_schema` / slow log |

> 详见 `mysql.md`。
