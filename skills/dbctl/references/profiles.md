# profiles.yaml 完整格式指南

dbctl skill 通过 YAML 文件管理多个数据库连接 profile（PG / MySQL、多环境 tier）。本文档说明文件位置、字段含义、密码管理策略与示例。

## 一、文件位置

| 路径 | 角色 |
|---|---|
| `~/.dbctl/profiles.yaml` | **正式配置**。脚本默认加载这里。 |
| `~/.ccb-dev/skills/dbctl/profiles/profiles.example.yaml` | **回退示例**。`~/.dbctl/profiles.yaml` 不存在时使用，并在 stderr 给出黄色 warning。 |

初始化：

```bash
mkdir -p ~/.dbctl
cp ~/.ccb-dev/skills/dbctl/profiles/profiles.example.yaml ~/.dbctl/profiles.yaml
# 然后按本文档修改连接信息、密码字段
```

回退触发条件：`~/.dbctl/profiles.yaml` 文件不存在。注意「存在但为空」不会回退——脚本会正常加载并认为没有 profile。

## 二、顶层结构

```yaml
version: 1                       # 预留，目前固定 1
default: local-pg                # 预留：未指定 profile 时使用的默认名（当前未由脚本自动使用）

profiles:
  <name>:
    ...                          # 见下节字段表
  <name2>:
    ...

safety:                          # 全局安全策略
  require_confirmation_tiers: [sit, uat, ver, prod]
  double_confirmation_tiers: [prod]
  blocked_operations: []         # 例：["DROP DATABASE", "TRUNCATE"]
```

## 三、profile 字段表

| 字段 | 类型 | 必填 | 默认 | 说明 |
|---|---|---|---|---|
| `type` | `postgres` \| `mysql` | 是 | — | 数据库类型。决定连接驱动与 connstr 输出格式。 |
| `tier` | `dev` \| `sit` \| `uat` \| `ver` \| `prod` | 否 | `dev` | 环境 tier。决定写操作确认强度，详见 [constraints.md](./constraints.md)。 |
| `host` | string | 是 | — | 主机名 / IP。 |
| `port` | int | 否 | PG=5432, MySQL=3306 | 端口。 |
| `user` | string | 是 | — | 用户名。 |
| `password` | string \| null | 否 | `null` | 见下节「密码管理」。 |
| `database` | string \| null | 否 | `null` | 默认库。`null` 表示不预选，PG 会用 user 同名库，MySQL 连上后用 `USE`。 |
| `sslmode` | string | PG only | `prefer` | PG SSL 模式：`disable` / `allow` / `prefer` / `require` / `verify-ca` / `verify-full`。 |
| `charset` | string | MySQL only | `utf8mb4` | MySQL 字符集。 |

非法 `type` / `tier` 会让脚本 exit 1。`tier` 决定确认强度的速查见 [constraints.md §七](./constraints.md)。

## 四、tier 取值与确认语义

| tier | 用途 | 写操作确认强度 |
|---|---|---|
| `dev` | 本地开发 / CI 测试库 | 单次确认（AskUserQuestion） |
| `sit` | 系统集成测试 | 单次确认 |
| `uat` | 用户验收 | 单次确认 |
| `ver` | 验证环境 | 单次确认 |
| `prod` | **生产环境** | **双重确认**：AskUserQuestion + 输入 `CONFIRM <profile_name>`；破坏性操作三重确认 |

完整的操作分级表见 [constraints.md §二](./constraints.md)。

## 五、password 字段三种模式

`password` 是整个配置最敏感的字段。支持三种写法，优先级从前到后递增：

### 5.1 `password: null` — 走外部凭证文件

```yaml
local-pg:
  password: null
```

- **PG**：连接时不传 password，依赖 `~/.pgpass`（格式：`host:port:database:user:password`）或本机 trust / peer 鉴权。
- **MySQL**：连接时不传 password，依赖 `~/.my.cnf` 的 `[client]` 段或 socket 鉴权。

适用：本地开发库、有 OS 鉴权的环境。

### 5.2 `password: ${ENV_VAR}` — 引用环境变量（推荐）

```yaml
app-prod:
  password: ${APP_PROD_PASSWORD}
```

- 脚本启动时用正则 `\$\{([A-Z_][A-Z0-9_]*)\}` 匹配并替换为 `os.environ[VAR]`。
- **环境变量未设置 → 脚本 exit 1**，消息形如 `error: profile 'app-prod' 引用了未设置的环境变量 $APP_PROD_PASSWORD`。
- 变量名必须以大写字母或下划线开头，后跟大写字母 / 数字 / 下划线。
- 也支持部分嵌入，如 `password: prefix-${MY_VAR}-suffix`（同规则替换）。

适用：生产库 / SIT / UAT / 任何需要明确密码的场景。**所有 prod tier 强烈建议用此模式**——脚本会对 prod tier + 明文密码额外打红色 warning。

### 5.3 `password: 明文字符串` — 明文（不推荐）

```yaml
some-db:
  password: hunter2
```

仅建议本地 dev 使用。prod tier 出现明文密码时脚本会在 stderr 打印：

```
warn: profile 'xxx' 是 prod tier 且 password 是明文，建议改用 ${ENV_VAR} 引用环境变量。
```

## 六、safety 字段（全局安全策略）

```yaml
safety:
  require_confirmation_tiers: [sit, uat, ver, prod]   # 这些 tier 的写操作必须确认
  double_confirmation_tiers: [prod]                   # 这些 tier 必须双重确认
  blocked_operations: []                              # 即使确认也拒绝，例：["DROP DATABASE"]
```

- `require_confirmation_tiers`：dev 不在内 = dev 写操作可由 safety.py 单次确认即通过。
- `double_confirmation_tiers`：通常至少包含 `prod`。
- `blocked_operations`：字符串匹配的 SQL 关键词黑名单。留空 `[]` = 不禁止。

`safety.py` 在分析阶段会读取这些字段并附加到返回的 JSON 里。详见 constraints.md。

## 七、完整 profile 示例

### 7.1 本地开发 PG（trust 鉴权）

```yaml
profiles:
  local-pg:
    type: postgres
    tier: dev
    host: localhost
    port: 5432
    user: myuser
    password: null               # 本机 trust，或 ~/.pgpass
    database: my_app_db
    sslmode: prefer
```

### 7.2 远程生产 PG（示例）

```yaml
profiles:
  app-prod:
    type: postgres
    tier: prod                   # 所有写操作双重确认（CONFIRM app-prod）
    host: prod-db.example.com
    port: 5432
    user: app_dbo
    password: ${APP_PROD_PASSWORD}
    database: app_prod
    sslmode: prefer
```

使用前：`export APP_PROD_PASSWORD=...`（放进 `~/.zshrc` / `~/.bashrc` 或 1Password CLI）。

### 7.3 本地 MySQL / MariaDB

```yaml
profiles:
  local-mysql:
    type: mysql
    tier: dev
    host: 127.0.0.1
    port: 3306
    user: root
    password: ${LOCAL_MYSQL_ROOT_PASSWORD}
    database: null               # 不预选库，连上后 USE
    charset: utf8mb4
```

### 7.4 SIT MySQL（模板）

```yaml
profiles:
  sit-mysql:
    type: mysql
    tier: sit                    # 写操作单次确认
    host: sit-db.example.com
    port: 3306
    user: app_user
    password: ${SIT_MYSQL_PASSWORD}
    database: app_db
    charset: utf8mb4
```

## 八、环境变量的几种设置方式

### 方式 1：shell 配置文件

```bash
echo 'export APP_PROD_PASSWORD="your-secret"' >> ~/.zshrc
source ~/.zshrc
```

优点：简单。缺点：密码以明文存在 `~/.zshrc`（注意文件权限 `chmod 600`）。

### 方式 2：1Password CLI（op）

```bash
export APP_PROD_PASSWORD="$(op read 'op://Private/app-prod/password')"
```

适合不想在磁盘留明文的场景。需要 `op` 已登录。

### 方式 3：`~/.pgpass`（仅 PG）

```text
# ~/.pgpass，chmod 600
prod-db.example.com:5432:app_prod:app_dbo:actual-password
localhost:5432:*:myuser:
```

profile 里 `password: null` 即可触发使用。`~/.pgpass` 格式：`host:port:database:user:password`，`*` 通配。

### 方式 4：`~/.my.cnf`（仅 MySQL）

```ini
# ~/.my.cnf，chmod 600
[client]
host=127.0.0.1
user=root
password=your-secret
```

profile 里 `password: null` 即可触发使用。

## 九、安全最佳实践

1. **prod tier 永远用 `${ENV_VAR}` 或 `~/.pgpass` / `~/.my.cnf`**——不要写明文。
2. **限制配置文件权限**：`chmod 600 ~/.dbctl/profiles.yaml ~/.pgpass ~/.my.cnf`。
3. **`blocked_operations` 黑名单**：把 `DROP DATABASE` / `TRUNCATE` 这类即使确认也危险的 SQL 加进去，作为最后一道防线。
4. **不在 git 仓库提交 `~/.dbctl/profiles.yaml`**——`profiles.example.yaml` 是模板，可入库；用户实际配置只放在 `~/.dbctl/`。
5. **`profiles.py show --reveal` 谨慎使用**：明文密码会输出到 stdout，避免在共享屏幕 / 录屏 / 聊天截图里执行。
6. **共享 profile 文件时先脱敏**：移除所有 `${VAR}` 对应的 export，让对端自己设环境变量。
