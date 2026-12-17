# MySQL / MariaDB 速查（dbctl references）

> dbctl skill 的 MySQL 专属参考。配合 `profiles.py connstr <name>` 拿到连接串后，直接用原生 `mysql` / `mysqldump` 操作。

## 1. 连接

### 通过 dbctl profile 拼 mysql 命令

```bash
# profiles.py connstr 输出可直接插入 mysql 的连接串
mysql "$(uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr local-mysql)"

# 跑一条 SQL
mysql "$(uv run ... python profiles.py connstr local-mysql)" -e "SHOW DATABASES;"

# 从文件执行
mysql "$(uv run ... python profiles.py connstr local-mysql)" < /path/to/script.sql

# 指定默认字符集（强烈推荐）
mysql --default-character-set=utf8mb4 ... -e "SELECT ..."
```

### 密码安全（避免 --password 在命令行）

`ps aux` 能看到所有进程的完整命令行，包括 `--password=xxx`。三种安全方式：

```bash
# 方式 1: 交互式提示（最安全，但不适合脚本）
mysql -h ... -u ... -p   # -p 后不要直接写密码

# 方式 2: MYSQL_PWD 环境变量（dbctl snapshot.py 用的就是这个）
export MYSQL_PWD=secret
mysql -h ... -u ... -e "SELECT 1;"

# 方式 3: --defaults-extra-file（推荐给脚本 / cron）
# 文件 ~/.my.cnf.client（chmod 600）：
#   [client]
#   host=...
#   user=...
#   password=...
mysql --defaults-extra-file=~/.my.cnf.client
```

### 常用 mysql 启动参数

```bash
mysql -h ... -P 3306 -u ... -p           # 基础
mysql -A                                  # 不预读表元数据（库多时启动快很多）
mysql -D dbname                           # 进入后直接 USE dbname
mysql --default-character-set=utf8mb4     # 强制会话字符集
mysql -v                                  # verbose（输出执行的 SQL）
mysql --force                             # 出错继续（批量脚本）
mysql --table                             # 表格输出（默认）
mysql -B                                  # batch 模式：tab 分隔，无框线
mysql -N                                  # 无列名
mysql -H                                  # HTML 输出
```

## 2. 元数据查询

### SHOW 系列（最高频）

```sql
SHOW DATABASES;
SHOW TABLES;                          -- 当前库
SHOW TABLES FROM other_db;
SHOW TABLES LIKE 'user%';

DESC users;                           -- 表结构（等价于 DESCRIBE）
SHOW COLUMNS FROM users;              -- 同上
SHOW COLUMNS FROM users WHERE Field = 'id';

SHOW INDEX FROM users;                -- 索引详情
SHOW INDEX FROM users FROM dbname;    -- 跨库

SHOW CREATE TABLE users\G             -- 建表语句（\G 竖排显示，救命）
SHOW CREATE DATABASE dbname;

SHOW TABLE STATUS\G                   -- 当前库所有表的 Engine / Rows / Data_length / ...
SHOW TABLE STATUS LIKE 'users'\G

SHOW PROCESSLIST;                     -- 活跃连接（完整 SQL 用 SHOW FULL PROCESSLIST）
SHOW FULL PROCESSLIST;

SHOW VARIABLES LIKE 'character_set%';
SHOW VARIABLES LIKE 'innodb_buffer_pool_size';
SHOW GLOBAL STATUS LIKE 'Innodb_row_lock%';
SHOW ENGINE INNODB STATUS\G           -- InnoDB 内部状态（死锁 / 锁等待）

SHOW MASTER STATUS\G                  -- binlog 位点（主从配置）
SHOW SLAVE STATUS\G                   -- 从库同步状态
SHOW BINARY LOGS;                     -- 可用 binlog 列表
```

### information_schema（程序化查询）

```sql
-- 所有用户表（跨库）
SELECT table_schema, table_name, engine, table_collation,
       table_rows,
       ROUND((data_length + index_length) / 1024 / 1024, 2) AS size_mb
FROM information_schema.tables
WHERE table_schema NOT IN ('mysql', 'information_schema', 'performance_schema', 'sys')
  AND table_type = 'BASE TABLE'
ORDER BY size_mb DESC
LIMIT 20;

-- 某表的列详情
SELECT column_name, data_type, column_type, is_nullable, column_default,
       column_key, extra, character_set_name, collation_name
FROM information_schema.columns
WHERE table_schema = 'mydb' AND table_name = 'users'
ORDER BY ordinal_position;

-- 某表的索引（更结构化的 SHOW INDEX）
SELECT index_name, non_unique, seq_in_index, column_name,
       cardinality, index_type
FROM information_schema.statistics
WHERE table_schema = 'mydb' AND table_name = 'users'
ORDER BY index_name, seq_in_index;

-- 所有外键
SELECT constraint_name, table_name, column_name,
       referenced_table_name, referenced_column_name
FROM information_schema.key_column_usage
WHERE table_schema = 'mydb'
  AND referenced_table_name IS NOT NULL;

-- 表约束（PK / UNIQUE / FK / CHECK）
SELECT constraint_name, constraint_type
FROM information_schema.table_constraints
WHERE table_schema = 'mydb' AND table_name = 'users';
```

## 3. EXPLAIN 解读

> 注意：MySQL 8.0+ 用 `EXPLAIN ANALYZE` 才显示实际执行耗时；老版本只有估算值。

```sql
EXPLAIN       SELECT ...;           -- 估算
EXPLAIN ANALYZE SELECT ...;         -- 8.0+，实际执行并显示耗时
EXPLAIN FORMAT=TREE SELECT ...;     -- 8.0+，树状输出
```

### EXPLAIN 列速读（传统表格输出）

| 列 | 含义 | 关注点 |
|---|---|---|
| **id** | SELECT 的序号 | 相同 id 表示同一查询块；NULL 表示用于上层结果集 |
| **select_type** | SELECT 类型 | `SIMPLE`（简单查询）/ `PRIMARY`（外层）/ `SUBQUERY` / `DERIVED`（派生表）/ `UNION` |
| **table** | 表名（可能是派生表名 `<derived2>`） | 顺序表示读取顺序 |
| **type**（最关键）| 访问类型 | 见下表 |
| **possible_keys** | 可能用到的索引 | NULL = 没有可用索引 |
| **key** | 实际选用的索引 | NULL 表示没用索引（红旗） |
| **key_len** | 索引使用的字节数 | 判断复合索引用了几列 |
| **ref** | 索引比较的对象 | `const` / `func` / `db.t1.col` |
| **rows** | 估算读取行数 | 越小越好 |
| **filtered** | 过滤后剩余比例（%） | 100 最好；很低说明扫了很多无效行 |
| **Extra** | 额外信息 | 见下 |

### type 列的等级（从好到坏）

```
system > const > eq_ref > ref > fulltext > ref_or_null > index_merge >
unique_subquery > index_subquery > range > index > ALL
```

| type | 含义 |
|---|---|
| **const / system** | 主键 / 唯一索引等值查询，最多 1 行（最优） |
| **eq_ref** | join 时用主键 / 唯一索引等值（每个外层行只匹配 1 行，最优 join） |
| **ref** | 普通索引等值（可能多行） |
| **range** | 索引范围扫描（BETWEEN, >, IN） |
| **index** | 扫描整个索引（顺序读，不回表；不如 ref 但好于 ALL） |
| **ALL** | **全表扫描（红旗）** |

### Extra 列的红旗

| Extra 值 | 说明 | 是否坏 |
|---|---|---|
| `Using index` | 覆盖索引，无需回表 | ✅ 最优 |
| `Using where` | 用 WHERE 过滤 | 正常 |
| `Using index condition` | ICP（索引下推，5.6+） | ✅ 优化 |
| **`Using filesort`** | 额外排序（filesort） | ⚠️ 可能慢，关注排序数据量 |
| **`Using temporary`** | 用临时表（GROUP BY / DISTINCT 常见） | ⚠️ 可能慢，特别在磁盘临时表 |
| **`Using join buffer`** | join 用了 Block Nested Loop（无索引 join） | 🔴 加索引 |
| `Using MRR` | 多范围读优化 | ✅ |
| `Select tables optimized away` | 优化器已算出结果，无需扫表 | ✅ 最优 |
| `Impossible WHERE` | WHERE 恒假 | 检查逻辑 |
| `No tables used` | 无 FROM 子句 | 正常 |

### EXPLAIN ANALYZE（MySQL 8.0+）示例

```
-> Sort: u.name  (actual time=120..130 rows=1000 loops=1)
    -> Filter: (u.status = 'active')  (actual time=10..100 rows=850 loops=1)
        -> Index lookup on u using PRIMARY  (cost=... rows=1000)
```

每行有 `actual time`、`rows`、`loops`——读法与 PG 类似：第一段时间是首次到达该节点，第二段是结束；注意 loops 累积。

## 4. 字符集与排序规则（最容易踩的坑）

### 字符集选型

| 字符集 | 字节 | 说明 |
|---|---|---|
| `utf8`（即 `utf8mb3`）| 1-3 | **3 字节，存不下 emoji 和生僻字，已被废弃。禁止新建表使用！** |
| `utf8mb4` | 1-4 | **正确选择**，完整 UTF-8 |
| `utf16` / `utf32` | 2 / 4 | 极少用 |
| `latin1` | 1 | 历史遗留，仅 ASCII / 西欧字符 |
| `ascii` | 1 | 纯 ASCII |

> MySQL 8.0 起 `utf8` 默认指向 `utf8mb3`，并在未来版本移除。**新建任何表都必须用 `utf8mb4`**。

### 排序规则（collation）

| Collation | 说明 |
|---|---|
| **`utf8mb4_unicode_ci`** | **推荐**。基于 Unicode 排序规则，正确处理多语言。CI = case insensitive |
| `utf8mb4_general_ci` | 老规则，速度快但对某些字符排序错误（如 emoji、重音）。不推荐新表使用 |
| `utf8mb4_0900_ai_ci` | MySQL 8.0 默认，基于 Unicode 9.0，更准确；`ai` = accent insensitive |
| `utf8mb4_bin` | 二进制比较，区分大小写 |

```sql
-- 新建表（推荐配置）
CREATE TABLE users (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  email       VARCHAR(255)    NOT NULL,
  nickname    VARCHAR(64)     NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uk_email (email)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

-- 查看当前库 / 表的字符集
SELECT default_character_set_name, default_collation_name
FROM information_schema.schemata
WHERE schema_name = DATABASE();

SHOW VARIABLES LIKE 'character_set_database';
SHOW VARIABLES LIKE 'collation_database';

-- 会话级强制（防止客户端乱码）
SET NAMES utf8mb4;
```

### 引擎选择

| 引擎 | 用途 |
|---|---|
| **InnoDB**（默认）| **推荐**。事务、行锁、外键、MVCC、crash-safe |
| MyISAM | 历史遗留，无事务、表锁；新表禁止使用 |
| Memory | 内存表，重启丢数据；临时分析可用 |
| Archive | 压缩归档，只支持 INSERT / SELECT |

## 5. 常见坑

### 5.1 utf8 vs utf8mb4（emoji 写入失败）

```
Error: Incorrect string value: '\xF0\x9F\x98\x80' for column 'name'
```

原因：列字符集是 `utf8`（3 字节），存不下 4 字节的 emoji。解决：

```sql
-- 改列字符集（注意：如果已有的脏数据可能丢失，先备份！）
ALTER TABLE users MODIFY name VARCHAR(64)
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- 整表改
ALTER TABLE users CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

> 改字符集是 DDL，会重建表（在线 DDL 取决于版本 / 列是否被索引）。prod 上先在影子库验证。

### 5.2 sql_mode（严格模式）

```sql
SELECT @@sql_mode;
-- MySQL 5.7+ 默认:
--   ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,
--   ERROR_FOR_DIVISION_BY_ZERO,NO_AUTO_CREATE_USER,NO_ENGINE_SUBSTITUTION

-- 临时关掉（不推荐 prod 永久关闭）
SET SESSION sql_mode = 'STRICT_TRANS_TABLES';

-- 永久改：my.cnf
-- [mysqld]
-- sql_mode = ...
```

关键 flag：

| Flag | 作用 |
|---|---|
| `STRICT_TRANS_TABLES` | 事务表严格模式：超长 / 类型不符直接报错（推荐开启，否则会静默截断数据） |
| `ONLY_FULL_GROUP_BY` | 强制 GROUP BY 列出 SELECT 中所有非聚合列（PG 默认就这么严） |
| `NO_ENGINE_SUBSTITUTION` | CREATE TABLE 时若引擎不可用，报错而不是偷偷降级到 MyISAM |
| `NO_ZERO_DATE` / `NO_ZERO_IN_DATE` | 禁止 `0000-00-00` |

### 5.3 隐式提交（DDL 自动 commit）

MySQL 的 DDL（CREATE / ALTER / DROP / TRUNCATE / RENAME）会**隐式提交当前事务**：

```sql
BEGIN;
INSERT INTO log ...;        -- 未提交
ALTER TABLE users ADD COLUMN x INT;  -- 此处隐式 COMMIT 了上面的 INSERT！
ROLLBACK;                   -- 来不及了，INSERT 已经提交
```

> ⚠️ prod 上不要把 DML 和 DDL 混在同一个事务里。

### 5.4 主从复制延迟

```sql
-- 从库执行
SHOW SLAVE STATUS\G
-- 关注：
--   Slave_IO_Running: Yes
--   Slave_SQL_Running: Yes
--   Seconds_Behind_Master: 0     -- 延迟秒数，> 0 说明落后
--   Last_IO_Error / Last_SQL_Error

-- 5.7+ 可以看具体延迟分布（需要启用 performance_schema）
SELECT * FROM performance_schema.replication_connection_status;
SELECT * FROM performance_schema.replication_applier_status_by_worker;
```

延迟常见原因：从库 IO 慢、单线程 apply（5.7 之前 SQL 线程是单线程）、大事务、慢 DDL。

### 5.5 InnoDB 锁与死锁

```sql
-- 当前锁等待
SELECT * FROM performance_schema.data_locks;
SELECT * FROM performance_schema.data_lock_waits;

-- 老版本（5.6 / 5.7）
SHOW ENGINE INNODB STATUS\G
-- 关注 LATEST DETECTED DEADLOCK 段

-- 简化查询：谁阻塞谁
SELECT r.trx_id              AS waiting_trx,
       r.trx_mysql_thread_id AS waiting_thread,
       r.trx_query           AS waiting_query,
       b.trx_id              AS blocking_trx,
       b.trx_mysql_thread_id AS blocking_thread,
       b.trx_query           AS blocking_query
FROM information_schema.innodb_trx b
JOIN information_schema.innodb_lock_waits w ON w.blocking_trx_id = b.trx_id
JOIN information_schema.innodb_trx r       ON r.trx_id = w.requesting_trx_id;
```

避免死锁的常规做法：
- 所有事务按**相同顺序**访问表 / 行（如总是先锁父表再锁子表）。
- 事务尽量短；避免长事务持锁。
- 用 `SELECT ... FOR UPDATE` 显式声明意图，而不是隐式依赖外键。
- 隔离级别降到 `READ COMMITTED` 可减少间隙锁。

## 6. mysqldump 命令变体

```bash
# 只 schema（dbctl snapshot 用的就是这个）
mysqldump --no-data --skip-comments --routines --triggers \
  -h ... -u ... dbname > schema.sql

# 只数据
mysqldump --no-create-info --skip-triggers \
  -h ... -u ... dbname > data.sql

# 全量（schema + data）
mysqldump --routines --triggers --events \
  -h ... -u ... dbname > full.sql

# 一致性快照（InnoDB 推荐；相当于 REPEATABLE READ 启动事务）
mysqldump --single-transaction --quick \
  --routines --triggers --events \
  -h ... -u ... dbname > backup.sql

# 只导某张表
mysqldump dbname users > users.sql

# 按 WHERE 导出部分数据
mysqldump dbname users --where="created_at > '2026-01-01'" > users_recent.sql

# 所有库（含 mysql 系统库）
mysqldump --all-databases --routines --triggers > alldb.sql

# 自定义压缩 + 远程备份
mysqldump --single-transaction dbname | gzip > backup.sql.gz

# 排除某些大表
mysqldump --ignore-table=dbname.big_logs --ignore-table=dbname.audit_trail dbname > backup.sql
```

### 关键参数

| 参数 | 作用 |
|---|---|
| `--single-transaction` | InnoDB 一致性快照（推荐，不锁表） |
| `--quick`（默认开）| 不缓存整表到内存，逐行读取（大表必加） |
| `--routines` / `--triggers` / `--events` | 导出存储过程 / 触发器 / 事件 |
| `--no-data` | 只 schema |
| `--no-create-info` | 只数据，不输出 CREATE TABLE |
| `--skip-comments` | 去掉注释头（减少 diff 噪音，dbctl snapshot 用） |
| `--skip-add-locks` / `--skip-disable-keys` | 加速 restore 时的 tweak |
| `--default-character-set=utf8mb4` | 强制字符集（避免乱码） |
| `--where='...'` | 表级条件导出 |
| `--ignore-table=db.t` | 排除表 |
| `--master-data=2` | 在注释里记录 binlog 位点（便于建立从库） |

## 7. 恢复

```bash
# 方式 1: 重定向
mysql -h ... dbname < backup.sql

# 方式 2: 客户端内 source
mysql ... dbname
mysql> SET sql_log_bin = 0;     -- 从库上恢复时关 binlog（避免循环）
mysql> SOURCE /path/to/backup.sql;

# 压缩备份直接解压恢复
gunzip -c backup.sql.gz | mysql dbname

# 只恢复某张表（从全量备份里抽取）
sed -n '/-- Table structure for `users`/,/-- Table structure for `next_table`/p' backup.sql > users.sql
```

## 8. 慢查询日志

### 启用

```sql
-- 查看状态
SHOW VARIABLES LIKE 'slow_query_log%';
SHOW VARIABLES LIKE 'long_query_time';
SHOW VARIABLES LIKE 'log_queries_not_using_indexes';

-- 动态开启（重启失效）
SET GLOBAL slow_query_log = 'ON';
SET GLOBAL long_query_time = 1;              -- 超过 1 秒算慢
SET GLOBAL log_queries_not_using_indexes = 'ON';
SET GLOBAL slow_query_log_file = '/var/log/mysql/slow.log';

-- 永久：my.cnf
-- [mysqld]
-- slow_query_log = 1
-- slow_query_log_file = /var/log/mysql/slow.log
-- long_query_time = 1
-- log_queries_not_using_indexes = 1
```

### 分析

```bash
# 官方工具
mysqldumpslow -s t -t 10 /var/log/mysql/slow.log     # 按总耗时 Top 10
mysqldumpslow -s c -t 10 /var/log/mysql/slow.log     # 按次数 Top 10
mysqldumpslow -s r -t 10 /var/log/mysql/slow.log     # 按返回行数 Top 10

# 更强：pt-query-digest（Percona Toolkit）
pt-query-digest /var/log/mysql/slow.log
```

## 9. Performance Schema（5.7+）

> 内置，开销小，推荐代替 slow log 做持续监控。

```sql
-- 启用（5.7+ 默认启用）
SELECT * FROM performance_schema.setup_instruments
WHERE name LIKE '%statement/%';

-- 按 digest 聚合的语句统计（最有用的视图）
SELECT digest_text,
       count_star            AS calls,
       round(sum_timer_wait / 1e9, 2)   AS total_ms,
       round(avg_timer_wait / 1e9, 2)   AS avg_ms,
       sum_rows_examined,
       sum_rows_sent,
       first_seen, last_seen
FROM performance_schema.events_statements_summary_by_digest
WHERE digest_text IS NOT NULL
ORDER BY sum_timer_wait DESC
LIMIT 10;

-- Red flag：sum_rows_examined >> sum_rows_sent → 缺索引
```

> ⚠️ 5.7 默认只对当前连接开启；要看所有连接需 `UPDATE performance_schema.setup_consumers SET enabled = 'YES' WHERE name LIKE '%statements%';`

## 10. 与 PostgreSQL 对照（快速切换脑回路）

| 主题 | MySQL (InnoDB) | PostgreSQL |
|---|---|---|
| 默认隔离级别 | REPEATABLE READ | READ COMMITTED |
| 索引组织 | **聚集索引**（数据在主键索引叶子）| 堆表（索引指向 ctid） |
| 二级索引 | 存主键值，需再查主键索引 | 直接指向物理位置 |
| 无主键表 | 隐式生成 6 字节 ROWID | ctid（页号 + 行号） |
| 自增列 | `AUTO_INCREMENT`（表级计数器）| `SERIAL` / `IDENTITY`（序列） |
| 字符串大小写 | 默认 `_ci` collation **不区分** | 默认**区分** |
| UPSERT | `INSERT ... ON DUPLICATE KEY UPDATE` | `INSERT ... ON CONFLICT (...) DO ...` |
| 查看执行计划 | `EXPLAIN`（行式）+ `EXPLAIN ANALYZE`（8.0+，树状）| `EXPLAIN ANALYZE`（树状） |
| 死锁日志 | `SHOW ENGINE INNODB STATUS` | 服务端日志（`log_lock_waits = on`） |
| 慢查询 | `performance_schema` / slow log | `pg_stat_statements` |
| 全文检索 | `FULLTEXT INDEX` + `MATCH ... AGAINST` | `tsvector` + GIN 索引 |
| DDL 事务 | **不支持**（DDL 隐式 COMMIT） | 支持（可回滚 DDL） |

## 11. 客户端常用命令（mysql CLI 内）

```
\h           # 帮助
\u dbname    # USE dbname
\s           # 服务器状态（字符集 / 版本 / 连接 ID）
\#           # 重新连接
\d char      # 改语句分隔符（写存储过程时必用）
\t           # 关 pager
\T           # 开 pager（默认 less）
\G           # 把分号改成 \G，结果竖排显示（救命）
\! cmd       # 执行 shell
\system cmd  # 同上
\W           # 显示警告
\w           # 关闭警告
\q           # 退出
\. file.sql  # 等价于 SOURCE file.sql
```
