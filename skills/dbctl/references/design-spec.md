# 表设计规范速查（design-spec）

> 定位：**参考文档**，非强制策略。聚焦 OLTP PG/MySQL 实践，给 Claude 在写 DDL 时一个对齐业务的「作弊条」。
> 业务库以 MySQL 为主，PG 仅用于指标/分析层；本文件两种风格都给。

---

## 1. 命名规范

| 项 | 规范 | 示例 |
|---|---|---|
| 表名 | 全小写 + 下划线；**业务前缀 + 业务含义** | `ems_bill_commit_rule`、`sys_dict_dtl`、`mes_gsc_label` |
| 列名 | snake_case；应用层再转驼峰 | `create_user_code` → Java `createUserCode` |
| 主键 | 固定 `id` | — |
| 唯一索引 | `uidx_<表简写>_<字段>` | `uidx_dict_code (dict_code)` |
| 普通索引 | `idx_<表简写>_<字段>` | `idx_field01 (field01)` |
| 复合索引 | `idx_<表简写>_<f1>_<f2>` | `idx_dict_field_code (dict_code, field_code)` |
| 外键 | **不用物理 FK**，关系走应用层 | — |
| 扩展字段 | `attribute1` … `attribute15`（预留） | `attribute6 varchar(200) DEFAULT NULL COMMENT '扩展字段6'` |

业务前缀按系统：`ems_`（资金）、`sys_`（系统）、`mes_`（送装）、`bd_`（基础数据）、`pms_`（项目）等。

---

## 2. 通用字段（每张业务表必含）

带 ★ 是强制项；带 ○ 按需选用。

| 列名 | MySQL 类型 | 默认值 | COMMENT | 说明 |
|---|---|---|---|---|
| ★ `id` | `bigint(20)` | `AUTO_INCREMENT` | '自增Id' | 主键，禁用复合主键 |
| ★ `delete_flag` | `smallint(2)` | `0` | '数据状态 0-正常 1-删除' | 软删除标识，**禁物理 DELETE** |
| ★ `version` | `int(11)` | `0` | '数据版本' | 乐观锁 |
| ★ `create_time` | `datetime` | `current_timestamp()` | '创建日期' | — |
| ★ `update_time` | `datetime` | `current_timestamp() ON UPDATE current_timestamp()` | '更新日期' | — |
| ★ `create_user_code` | `varchar(64)` | `'system'` | '创建人' | — |
| ★ `update_user_code` | `varchar(64)` | `'system'` | '修改人' | — |
| ★ `tenant_code` | `varchar(64)` | NOT NULL | '租户编码' | 多租户隔离 |
| ○ `park_code` | `varchar(64)` | — | '园区编码' | 多园区 |
| ○ `remark` / `description` | `varchar(500)` | NULL | '备注' / '描述' | — |
| ○ `attribute1` … `attribute15` | `varchar(200)` | NULL | '扩展字段N' | 预留扩展 |

PG 适配：`bigint AUTO_INCREMENT` → `bigserial` 或 `bigint GENERATED ALWAYS AS IDENTITY`；`current_timestamp() ON UPDATE` 需配触发器或应用层维护（见第 10 节模板）。

---

## 3. 数据类型

| 业务含义 | MySQL | PostgreSQL | 备注 |
|---|---|---|---|
| 主键 ID | `bigint(20) AUTO_INCREMENT` | `bigserial` | **不用 int**，统一 bigint |
| 外部业务 ID | `bigint(20)` | `bigint` | 如 `out_id`、`parent_org_id` |
| 编码类（短） | `varchar(32)` | `varchar(32)` | `dict_code`、`order_no` |
| 编码类（中） | `varchar(64)` | `varchar(64)` | `tenant_code`、`channel_code` |
| 编码类（长） | `varchar(128)` / `varchar(240)` | 同 | `tax_service_type_name` |
| 名称类 | `varchar(100)` / `varchar(256)` | 同 | `person_name` |
| 备注类 | `varchar(500)` | 同 | — |
| 长文本 | `longtext` | `text` | 仅必要时 |
| 金额 | `decimal(22,3)` 或 `decimal(18,2)` | `numeric(22,3)` | **禁用 float/double**，保留 2-3 位小数 |
| 数量 | `int` / `bigint(20)` | `integer` / `bigint` | — |
| 状态标识 | `smallint(2)` 或 `varchar(2)` | `smallint` 或 `varchar(2)` | `0/1`、`Y/N` |
| 时间 | `datetime` | `timestamp` | — |
| 布尔 | `varchar(2)` | `varchar(2)` 或 `boolean` | 业务风格用 `Y/N`，不用 `boolean` |

> 强约束：**除 ODS 层外，不允许全部 string**。字段类型按实际含义定义。

---

## 4. 索引规范

**命名**（见第 1 节）：主键固定、唯一索引 `uidx_*`、普通索引 `idx_*`。

**何时加索引**：
- 高频查询字段（`tenant_code`、`tenant_code + park_code` 复合）必加
- 外键关系列（即使没有物理 FK）必加，避免 JOIN 全表扫描
- 唯一业务键（如 `dict_code`、`order_no`）用唯一索引

**避免**：
- 不在低基数列（如单独的 `delete_flag`）建索引
- 避免 `LIKE '%xxx%'` 前缀模糊查询走索引列
- 避免在索引列上做函数运算：`WHERE LOWER(name) = 'x'` 会失效

**PG 软删除部分索引**（推荐做法）：
```sql
CREATE INDEX idx_xxx_active ON tbl(xxx) WHERE delete_flag = 0;
```
只对未删除行建索引，体积小、命中率高。

**MySQL 软删除索引**：MySQL 不支持部分索引，可建复合索引 `(delete_flag, <查询字段>)`，但只在 delete_flag 选择性极差时反而拖慢——评估后再加。

---

## 5. 字符集 / 引擎

| 项 | MySQL | PostgreSQL |
|---|---|---|
| 字符集 | `utf8mb4` | `UTF8`（server 级，建库时定） |
| 排序规则 | `utf8mb4_unicode_ci`（默认）或 `utf8mb4_bin`（大小写敏感场景） | `zh_CN.utf8` 或 ICU 默认 |
| 存储引擎 | `InnoDB`（强制，支持事务 + 行锁） | — |

**PG 字符串**：`varchar(N)` 与 `text` 语义等价（PG 对 varchar 无性能优势），按可读性选；长度仅作为约束。

---

## 6. 软删除模式（delete_flag）

**核心规则：业务表永远不物理 DELETE**。

- `delete_flag=0` 正常 / `delete_flag=1` 已删除
- 所有查询默认带 `WHERE delete_flag = 0`
- 唯一索引若需兼容已删除行：MySQL 用 `delete_flag` 拼到唯一键 `(code, delete_flag)`；PG 用部分索引 `WHERE delete_flag = 0`
- 清理历史数据的真正"删除"走离线任务 + 归档表，不在 OLTP 路径做

```sql
-- 标准软删除（不要 DELETE FROM）
UPDATE ems_bill_commit_rule
SET delete_flag = 1, version = version + 1, update_time = NOW(), update_user_code = ?
WHERE id = ? AND delete_flag = 0 AND version = ?;
```

---

## 7. 乐观锁模式（version）

```sql
-- 标准 UPDATE：必须带 version WHERE，同时 version + 1
UPDATE ems_account
SET balance = ?, version = version + 1, update_time = NOW(), update_user_code = ?
WHERE id = ? AND version = ? AND delete_flag = 0;
-- affected rows = 0 → 并发冲突，业务层重试或报错
```

- 每次 UPDATE 都 `version = version + 1`
- WHERE 带 `version = ?`（业务层读到的旧值）
- affected_rows = 0 → 说明期间被别的请求改过，业务层重试或报冲突
- 与软删除配合：`SET delete_flag = 1, version = version + 1` 也走乐观锁

---

## 8. 多租户模式（tenant_code）

- 每张业务表都带 `tenant_code varchar(64) NOT NULL`
- **所有查询**（含 UPDATE/DELETE 的 WHERE）必须带 `tenant_code = ?`
- 复合索引首选 `(tenant_code, <高频字段>)`，让索引前缀就能过滤租户
- 跨租户查询（运维 / 报表）单独走"超管"路径，业务代码默认禁止跨租户

```sql
-- 错误（漏租户隔离）
SELECT * FROM ems_account WHERE account_code = ?;

-- 正确
SELECT id, account_code, balance, version
FROM ems_account
WHERE tenant_code = ? AND account_code = ? AND delete_flag = 0;
```

---

## 9. ER 约定（OLTP 不用物理 FK）

**OLTP 库一律不用 `FOREIGN KEY` 约束**：
- 写性能受 FK 检查拖累
- 分库分表 / 跨实例时物理 FK 失效
- DDL 变更（如清表重建）受 FK 依赖阻塞

**替代方案**：
- 应用层保证完整性（service 校验父记录存在）
- 关联列必加索引（`idx_<表简>_<parent_id>`）
- 数据一致性走对账任务 + 定时校验脚本

PG / MySQL 同此规则。

---

## 10. CREATE TABLE 模板

### 10.1 MySQL 模板（业务风格，直接可改）

```sql
CREATE TABLE IF NOT EXISTS `ems_xxx_xxx` (
  `id`                bigint(20)    NOT NULL AUTO_INCREMENT  COMMENT '自增Id',
  `tenant_code`       varchar(64)   NOT NULL                 COMMENT '租户编码',
  `xxx_code`          varchar(64)   NOT NULL                 COMMENT 'xxx编码',
  `xxx_name`          varchar(256)  DEFAULT NULL             COMMENT 'xxx名称',
  `amount`            decimal(18,2) NOT NULL DEFAULT 0.00    COMMENT '金额',
  `status`            smallint(2)   NOT NULL DEFAULT 0       COMMENT '状态 0-初始 1-生效',
  `remark`            varchar(500)  DEFAULT NULL             COMMENT '备注',

  -- 标准通用字段
  `delete_flag`       smallint(2)   NOT NULL DEFAULT 0       COMMENT '数据状态 0-正常 1-删除',
  `version`           int(11)       NOT NULL DEFAULT 0       COMMENT '数据版本',
  `create_time`       datetime      NOT NULL DEFAULT current_timestamp() COMMENT '创建日期',
  `update_time`       datetime      NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp() COMMENT '更新日期',
  `create_user_code`  varchar(64)   NOT NULL DEFAULT 'system' COMMENT '创建人',
  `update_user_code`  varchar(64)   NOT NULL DEFAULT 'system' COMMENT '修改人',

  -- 预留扩展（按需）
  `attribute1`        varchar(200)  DEFAULT NULL             COMMENT '扩展字段1',

  PRIMARY KEY (`id`),
  UNIQUE KEY `uidx_xxx_tenant_code` (`tenant_code`, `xxx_code`),
  KEY `idx_xxx_status` (`tenant_code`, `status`, `delete_flag`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='xxx业务表';
```

### 10.2 PostgreSQL 模板（业务风格适配）

```sql
CREATE TABLE IF NOT EXISTS ems_xxx_xxx (
  id                BIGSERIAL                              ,
  tenant_code       varchar(64)    NOT NULL                ,
  xxx_code          varchar(64)    NOT NULL                ,
  xxx_name          varchar(256)                           ,
  amount            numeric(18,2)  NOT NULL DEFAULT 0.00   ,
  status            smallint       NOT NULL DEFAULT 0      ,

  -- 标准通用字段（PG 无 ON UPDATE current_timestamp，靠触发器维护 update_time）
  delete_flag       smallint       NOT NULL DEFAULT 0      ,
  version           integer        NOT NULL DEFAULT 0      ,
  create_time       timestamp      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  update_time       timestamp      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  create_user_code  varchar(64)    NOT NULL DEFAULT 'system',
  update_user_code  varchar(64)    NOT NULL DEFAULT 'system',

  attribute1        varchar(200)                            ,

  PRIMARY KEY (id),
  UNIQUE (tenant_code, xxx_code)
);

-- 部分索引：只对未删除行建索引，体积小、命中率高
CREATE INDEX IF NOT EXISTS idx_ems_xxx_status
  ON ems_xxx_xxx (tenant_code, status)
  WHERE delete_flag = 0;

-- 触发器：自动维护 update_time（PG 没有 ON UPDATE current_timestamp）
CREATE OR REPLACE FUNCTION set_update_time() RETURNS trigger AS $$
BEGIN
  NEW.update_time = CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_ems_xxx_update_time
  BEFORE UPDATE ON ems_xxx_xxx
  FOR EACH ROW EXECUTE FUNCTION set_update_time();

COMMENT ON TABLE  ems_xxx_xxx                  IS 'xxx业务表';
COMMENT ON COLUMN ems_xxx_xxx.id               IS '自增Id';
COMMENT ON COLUMN ems_xxx_xxx.tenant_code      IS '租户编码';
COMMENT ON COLUMN ems_xxx_xxx.xxx_code         IS 'xxx编码';
COMMENT ON COLUMN ems_xxx_xxx.amount           IS '金额';
COMMENT ON COLUMN ems_xxx_xxx.status           IS '状态 0-初始 1-生效';
COMMENT ON COLUMN ems_xxx_xxx.delete_flag      IS '数据状态 0-正常 1-删除';
COMMENT ON COLUMN ems_xxx_xxx.version          IS '数据版本';
COMMENT ON COLUMN ems_xxx_xxx.create_time      IS '创建日期';
COMMENT ON COLUMN ems_xxx_xxx.update_time      IS '更新日期';
COMMENT ON COLUMN ems_xxx_xxx.create_user_code IS '创建人';
COMMENT ON COLUMN ems_xxx_xxx.update_user_code IS '修改人';
```

---

## 速查清单（写 DDL 前对照）

- [ ] 表名带业务前缀 + 全小写下划线？
- [ ] 主键 `id bigint/bigserial`（不是 int）？
- [ ] 9 个标准字段齐全（id / delete_flag / version / create_time / update_time / create_user_code / update_user_code / tenant_code + 业务主键）？
- [ ] 每个字段有中文 COMMENT？
- [ ] 金额用 `decimal/numeric`（不是 float/double）？
- [ ] 唯一键 / 高频查询字段都建了索引？
- [ ] 没用物理 FK？
- [ ] MySQL：`ENGINE=InnoDB CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci`？
- [ ] PG：`update_time` 配了触发器？
- [ ] 写操作走软删除（`delete_flag=1`）+ 乐观锁（`version+1 WHERE version=?`）？
