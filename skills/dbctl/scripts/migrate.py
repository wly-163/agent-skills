"""migrate.py — dbctl lightweight file-based migration tool ("alembic minimal").

Self-contained: duplicates the profile loader used by the other dbctl scripts
(profiles/safety/snapshot). Do not import from any sibling module.

Concept: sequential NNNN_<slug>.up.sql / NNNN_<slug>.down.sql files under
a local migrations-dir, with a `_dbctl_migrations` tracking table on the
target DB. No ORM, no autogenerate. Each apply/rollback runs inside a
single transaction and records/removes a row in `_dbctl_migrations`.

Usage:
    uv run --directory ~/.ccb-dev/skills/dbctl/scripts python migrate.py create  --profile=<name> "<desc>" [--migrations-dir=./migrations]
    uv run --directory ~/.ccb-dev/skills/dbctl/scripts python migrate.py status  --profile=<name> [--migrations-dir=./migrations]
    uv run --directory ~/.ccb-dev/skills/dbctl/scripts python migrate.py up      --profile=<name> [--to=N] [--migrations-dir=./migrations] [--confirm]
    uv run --directory ~/.ccb-dev/skills/dbctl/scripts python migrate.py rollback --profile=<name> [--to=N] [--migrations-dir=./migrations] [--confirm]
"""

from __future__ import annotations

import argparse
import hashlib
import os
import re
import sys
from datetime import datetime
from pathlib import Path
from typing import Any

import yaml

# rich for human-friendly output (tables, panels, syntax). Keep machine paths
# plain — but migrate.py is human-first, no JSON output mode needed.
from rich.console import Console
from rich.panel import Panel
from rich.syntax import Syntax
from rich.table import Table

# -----------------------------------------------------------------------------
# Constants
# -----------------------------------------------------------------------------

PROFILES_USER_PATH = Path.home() / ".dbctl" / "profiles.yaml"
PROFILES_EXAMPLE_PATH = Path(__file__).resolve().parent.parent / "profiles" / "profiles.example.yaml"

# Matches ${VAR_NAME} style env var references in profile password fields.
ENV_VAR_PATTERN = re.compile(r"\$\{([A-Z_][A-Z0-9_]*)\}")

VALID_TYPES = {"postgres", "mysql"}
VALID_TIERS = {"dev", "sit", "uat", "ver", "prod"}

MIGRATIONS_TABLE = "_dbctl_migrations"

console = Console()
err_console = Console(stderr=True)


# -----------------------------------------------------------------------------
# Profile loading (self-contained — duplicated across dbctl scripts)
# -----------------------------------------------------------------------------


def _resolve_profile_file() -> tuple[Path, bool]:
    """Return (profiles_path, is_example_fallback).

    Preference order:
      1. ~/.dbctl/profiles.yaml
      2. <skill>/profiles/profiles.example.yaml  (with stderr warning)
    """
    if PROFILES_USER_PATH.is_file():
        return PROFILES_USER_PATH, False
    if PROFILES_EXAMPLE_PATH.is_file():
        err_console.print(
            f"[yellow]warn: 未找到 {PROFILES_USER_PATH}，使用示例 {PROFILES_EXAMPLE_PATH}。"
            " 建议执行 `cp ~/.ccb-dev/skills/dbctl/profiles/profiles.example.yaml ~/.dbctl/profiles.yaml` 初始化。[/yellow]"
        )
        return PROFILES_EXAMPLE_PATH, True
    raise SystemExit(
        f"error: 找不到 profiles 文件。预期位置：{PROFILES_USER_PATH}；"
        f"回退位置也不存在：{PROFILES_EXAMPLE_PATH}"
    )


def _interpolate_password(raw: Any, profile_name: str) -> str | None:
    """Resolve a password field.

    - None        -> None  (caller uses ~/.pgpass / ~/.my.cnf)
    - ${VAR}      -> os.environ[VAR]; missing var -> exit 1
    - literal str -> returned as-is (with prod-tier warning emitted by caller)
    """
    if raw is None:
        return None
    if not isinstance(raw, str):
        raise SystemExit(f"error: profile '{profile_name}' 的 password 字段必须是 string 或 null")

    match = ENV_VAR_PATTERN.fullmatch(raw)
    if match:
        var_name = match.group(1)
        val = os.environ.get(var_name)
        if val is None:
            raise SystemExit(
                f"error: profile '{profile_name}' 引用了未设置的环境变量 ${var_name}。"
                f" 请先 `export {var_name}=...` 或在 shell 配置中设置。"
            )
        return val

    def _sub(m: re.Match[str]) -> str:
        name = m.group(1)
        v = os.environ.get(name)
        if v is None:
            raise SystemExit(
                f"error: profile '{profile_name}' 引用了未设置的环境变量 ${name}。"
            )
        return v

    return ENV_VAR_PATTERN.sub(_sub, raw)


def load_profiles() -> tuple[dict[str, dict[str, Any]], dict[str, Any]]:
    """Load and validate ~/.dbctl/profiles.yaml (or fallback).

    Returns (profiles_dict, safety_dict). Each profile dict has its password
    resolved: None means "use pgpass/my.cnf"; a string is the actual password.
    """
    path, _is_fallback = _resolve_profile_file()
    try:
        with path.open("r", encoding="utf-8") as fh:
            doc = yaml.safe_load(fh) or {}
    except yaml.YAMLError as exc:
        raise SystemExit(f"error: 解析 YAML 失败 ({path}): {exc}") from exc

    if not isinstance(doc, dict):
        raise SystemExit(f"error: {path} 顶层应是 mapping，实际是 {type(doc).__name__}")

    profiles = doc.get("profiles") or {}
    safety = doc.get("safety") or {}

    if not isinstance(profiles, dict):
        raise SystemExit("error: 'profiles' 字段必须是 mapping")
    if not isinstance(safety, dict):
        raise SystemExit("error: 'safety' 字段必须是 mapping")

    resolved: dict[str, dict[str, Any]] = {}
    for name, raw_prof in profiles.items():
        if not isinstance(raw_prof, dict):
            raise SystemExit(f"error: profile '{name}' 必须是 mapping")
        prof = dict(raw_prof)

        ptype = prof.get("type")
        tier = prof.get("tier", "dev")
        if ptype not in VALID_TYPES:
            raise SystemExit(
                f"error: profile '{name}' 的 type='{ptype}' 非法，必须是 {sorted(VALID_TYPES)}"
            )
        if tier not in VALID_TIERS:
            raise SystemExit(
                f"error: profile '{name}' 的 tier='{tier}' 非法，必须是 {sorted(VALID_TIERS)}"
            )

        raw_pw = prof.get("password")
        is_literal = isinstance(raw_pw, str) and not ENV_VAR_PATTERN.search(raw_pw)
        if is_literal and tier == "prod":
            err_console.print(
                f"[bold red]warn: profile '{name}' 是 prod tier 且 password 是明文，"
                f"建议改用 ${{ENV_VAR}} 引用环境变量。[/bold red]"
            )
        prof["password"] = _interpolate_password(raw_pw, name)
        prof["tier"] = tier
        prof["type"] = ptype

        resolved[name] = prof

    return resolved, safety


def get_profile(name: str) -> dict[str, Any]:
    """Load profiles and return the one named `name`, or exit 1 if missing."""
    profiles, _ = load_profiles()
    if name not in profiles:
        avail = ", ".join(sorted(profiles.keys())) or "(空)"
        raise SystemExit(f"error: 未找到 profile '{name}'。可用 profile: {avail}")
    return profiles[name]


# -----------------------------------------------------------------------------
# DB connection helpers
# -----------------------------------------------------------------------------


def _connect(profile: dict[str, Any]):
    """Open a connection to the profile's DB. Returns the connection object.

    - postgres: psycopg 3, password=None falls back to ~/.pgpass libpq default
    - mysql:    pymysql, password=None attempts ~/.my.cnf via read_default_file
    """
    ptype = profile["type"]
    if ptype == "postgres":
        try:
            import psycopg  # type: ignore
        except ImportError as exc:  # pragma: no cover
            raise SystemExit("error: 缺少 psycopg。请在 dbctl scripts 目录用 uv run 启动。") from exc

        kwargs: dict[str, Any] = {
            "host": profile.get("host", "localhost"),
            "port": profile.get("port", 5432),
            "user": profile.get("user"),
            "dbname": profile.get("database"),
            "sslmode": profile.get("sslmode", "prefer"),
            "connect_timeout": profile.get("connect_timeout", 10),
        }
        pw = profile.get("password")
        if pw is not None:
            kwargs["password"] = pw
        # password=None → libpq falls back to ~/.pgpass automatically.
        try:
            return psycopg.connect(**kwargs)
        except Exception as exc:
            raise SystemExit(f"error: 连接 PostgreSQL 失败: {exc}") from exc

    if ptype == "mysql":
        try:
            import pymysql  # type: ignore
        except ImportError as exc:  # pragma: no cover
            raise SystemExit("error: 缺少 pymysql。请在 dbctl scripts 目录用 uv run 启动。") from exc

        kwargs = {
            "host": profile.get("host", "127.0.0.1"),
            "port": profile.get("port", 3306),
            "user": profile.get("user"),
            "database": profile.get("database"),
            "charset": profile.get("charset", "utf8mb4"),
            "connect_timeout": profile.get("connect_timeout", 10),
            "autocommit": False,
        }
        pw = profile.get("password")
        if pw is not None:
            kwargs["password"] = pw
        else:
            # password=None → let pymysql read ~/.my.cnf for credentials.
            my_cnf = Path.home() / ".my.cnf"
            if my_cnf.is_file():
                kwargs["read_default_file"] = str(my_cnf)
        try:
            return pymysql.connect(**kwargs)
        except Exception as exc:
            raise SystemExit(f"error: 连接 MySQL 失败: {exc}") from exc

    raise SystemExit(f"error: 未知的 profile type '{ptype}'")


def _is_postgres(profile: dict[str, Any]) -> bool:
    return profile["type"] == "postgres"


# -----------------------------------------------------------------------------
# _dbctl_migrations tracking table
# -----------------------------------------------------------------------------


def _create_table_sql(profile: dict[str, Any]) -> str:
    """Return the CREATE TABLE IF NOT EXISTS for `_dbctl_migrations`."""
    if _is_postgres(profile):
        return (
            f"CREATE TABLE IF NOT EXISTS {MIGRATIONS_TABLE} ("
            "id SERIAL PRIMARY KEY, "
            "filename TEXT NOT NULL UNIQUE, "
            "applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), "
            "checksum TEXT)"
        )
    return (
        f"CREATE TABLE IF NOT EXISTS {MIGRATIONS_TABLE} ("
        "id INT AUTO_INCREMENT PRIMARY KEY, "
        "filename VARCHAR(255) NOT NULL UNIQUE, "
        "applied_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, "
        "checksum VARCHAR(64)"
        ") ENGINE=InnoDB DEFAULT CHARSET=utf8mb4"
    )


def _ensure_tracking_table(conn, profile: dict[str, Any]) -> None:
    """Create _dbctl_migrations if it does not yet exist (idempotent)."""
    sql = _create_table_sql(profile)
    cur = conn.cursor()
    try:
        cur.execute(sql)
        conn.commit()
    finally:
        cur.close()


def _fetch_applied(conn) -> dict[str, dict[str, str]]:
    """Return {filename: {applied_at, checksum}} for all applied migrations."""
    cur = conn.cursor()
    try:
        cur.execute(
            f"SELECT filename, applied_at, checksum FROM {MIGRATIONS_TABLE}"
        )
        rows = cur.fetchall()
    finally:
        cur.close()
    out: dict[str, dict[str, str]] = {}
    for row in rows:
        filename = row[0]
        applied_at = row[1]
        checksum = row[2]
        out[str(filename)] = {
            "applied_at": str(applied_at) if applied_at is not None else "",
            "checksum": str(checksum) if checksum is not None else "",
        }
    return out


# -----------------------------------------------------------------------------
# Migration file discovery + helpers
# -----------------------------------------------------------------------------


# Match NNNN_anything.up.sql — 4-digit zero-padded sequence prefix.
UP_FILE_RE = re.compile(r"^(\d{4})_(.+)\.up\.sql$")
DOWN_FILE_RE = re.compile(r"^(\d{4})_(.+)\.down\.sql$")


def _migrations_dir(args_migrations_dir: str) -> Path:
    """Resolve the migrations directory.

    Relative paths are resolved against the invoking shell's CWD (via $PWD),
    NOT the CWD that `uv run --directory` set. Without this, `--migrations-dir=./migrations`
    would write to the scripts/ directory (because uv changes cwd before running python)
    instead of the user's project directory.
    """
    p = Path(args_migrations_dir)
    if not p.is_absolute():
        # $PWD is maintained by the shell and reflects the user's original cwd,
        # which is preserved across `uv run --directory ...` invocations.
        base = Path(os.environ.get("PWD") or os.getcwd())
        p = base / p
    return p.resolve()


def _scan_up_files(migrations_dir: Path) -> list[tuple[int, str, Path]]:
    """Return sorted [(sequence, slug, path)] for every *.up.sql file."""
    if not migrations_dir.is_dir():
        return []
    found: list[tuple[int, str, Path]] = []
    for entry in sorted(migrations_dir.iterdir()):
        m = UP_FILE_RE.match(entry.name)
        if not m:
            continue
        if not entry.is_file():
            continue
        seq = int(m.group(1))
        slug = m.group(2)
        found.append((seq, slug, entry))
    found.sort(key=lambda t: t[0])
    return found


def _down_counterpart(up_path: Path) -> Path:
    """Return the .down.sql path corresponding to a .up.sql path."""
    return up_path.with_name(up_path.name[:-len(".up.sql")] + ".down.sql")


def _slugify(description: str) -> str:
    """Convert description to a filesystem-friendly slug.

    - lowercase
    - replace spaces/invalid chars with _
    - strip leading/trailing _
    - truncate to 40 chars (then re-strip trailing _)
    """
    s = description.strip().lower()
    # Replace anything that is not [a-z0-9] with _.
    s = re.sub(r"[^a-z0-9]+", "_", s)
    s = s.strip("_")
    if len(s) > 40:
        s = s[:40].rstrip("_")
    # If description had no usable chars, fall back to a placeholder.
    if not s:
        s = "migration"
    return s


def _next_sequence(up_files: list[tuple[int, str, Path]]) -> int:
    """Return next sequence number = max(existing) + 1, starting at 1."""
    if not up_files:
        return 1
    return max(seq for seq, _slug, _p in up_files) + 1


def _sha256(content: str) -> str:
    return hashlib.sha256(content.encode("utf-8")).hexdigest()


# -----------------------------------------------------------------------------
# SQL execution helpers
# -----------------------------------------------------------------------------


def _execute_migration_sql(cur, profile: dict[str, Any], sql: str) -> None:
    """Execute a full .up.sql / .down.sql file's content on the given cursor.

    - PG (psycopg 3): execute() handles multiple semicolon-separated statements
      in a single call.
    - MySQL (pymysql): execute() supports multi-statement when the connection
      was opened with a non-byte string SQL; we also use it as a single string.
    """
    if _is_postgres(profile):
        # psycopg 3 handles multiple statements in one execute() call.
        cur.execute(sql)
    else:
        # pymysql can execute multiple statements in one execute() when needed.
        cur.execute(sql)


# -----------------------------------------------------------------------------
# Subcommands
# -----------------------------------------------------------------------------


def cmd_create(args: argparse.Namespace) -> int:
    """Create a new migration pair: NNNN_<slug>.up.sql + .down.sql.

    Pure filesystem operation — never connects to the DB.
    """
    migrations_dir = _migrations_dir(args.migrations_dir)
    migrations_dir.mkdir(parents=True, exist_ok=True)

    description = args.description
    profile_name = args.profile
    slug = _slugify(description)
    up_files = _scan_up_files(migrations_dir)
    seq = _next_sequence(up_files)
    seq_str = f"{seq:04d}"

    base = f"{seq_str}_{slug}"
    up_path = migrations_dir / f"{base}.up.sql"
    down_path = migrations_dir / f"{base}.down.sql"

    if up_path.exists():
        raise SystemExit(
            f"error: 已存在 {up_path}。请检查 migrations 目录或换个描述。"
        )

    today = datetime.now().strftime("%Y-%m-%d")

    up_header = (
        f"-- Migration {seq_str}: {description}\n"
        f"-- Created: {today}\n"
        f"-- Profile: {profile_name}\n"
        f"-- Direction: UP\n"
        "\n"
        "-- Write your UP migration SQL below:\n"
    )
    down_header = (
        f"-- Migration {seq_str}: {description}\n"
        f"-- Created: {today}\n"
        f"-- Profile: {profile_name}\n"
        f"-- Direction: DOWN\n"
        "\n"
        "-- Write your DOWN (rollback) migration SQL below:\n"
    )

    up_path.write_text(up_header, encoding="utf-8")
    down_path.write_text(down_header, encoding="utf-8")

    console.print(f"[green]Created:[/green] {up_path}")
    console.print(f"[green]Created:[/green] {down_path}")
    console.print(
        f"\n[dim]下一步：编辑上述两个文件写入 SQL，然后 `migrate.py status --profile={profile_name}`"
        f" 查看待应用列表。[/dim]"
    )
    return 0


def cmd_status(args: argparse.Namespace) -> int:
    """List all migration files with APPLIED/PENDING status."""
    profile = get_profile(args.profile)
    migrations_dir = _migrations_dir(args.migrations_dir)
    up_files = _scan_up_files(migrations_dir)

    if not up_files:
        console.print(
            f"[yellow]migrations 目录为空或不存在：{migrations_dir}。"
            f" 先用 `create` 命令生成迁移文件。[/yellow]"
        )
        return 0

    conn = _connect(profile)
    try:
        _ensure_tracking_table(conn, profile)
        applied = _fetch_applied(conn)
    finally:
        conn.close()

    table = Table(title=f"migrations — profile [bold cyan]{args.profile}[/bold cyan]")
    table.add_column("SEQ", style="dim", justify="right")
    table.add_column("FILENAME", style="bold")
    table.add_column("STATUS")
    table.add_column("APPLIED_AT")

    n_pending = 0
    n_drifted = 0
    for seq, _slug, path in up_files:
        filename = path.name
        if filename in applied:
            # Compare checksum to detect drift.
            current = _sha256(path.read_text(encoding="utf-8"))
            stored = applied[filename].get("checksum", "")
            if stored and current != stored:
                status = "[yellow]DRIFTED[/yellow]"
                n_drifted += 1
            else:
                status = "[green]APPLIED[/green]"
            applied_at = applied[filename].get("applied_at", "")
        else:
            # For status display we also accept the .up.sql filename key.
            status = "[magenta]PENDING[/magenta]"
            applied_at = ""
            n_pending += 1
        table.add_row(f"{seq:04d}", filename, status, applied_at)

    console.print(table)

    foot: list[str] = []
    foot.append(f"共 {len(up_files)} 个文件，PENDING={n_pending}，APPLIED={len(up_files) - n_pending}")
    if n_drifted:
        foot.append(
            f"[yellow]⚠ {n_drifted} 个已应用文件内容与 apply 时不一致（DRIFTED），"
            "回滚前请先核对。[/yellow]"
        )
    console.print("\n".join(foot))
    return 0


def cmd_up(args: argparse.Namespace) -> int:
    """Apply pending UP migrations in sequence order."""
    profile = get_profile(args.profile)
    migrations_dir = _migrations_dir(args.migrations_dir)
    up_files = _scan_up_files(migrations_dir)

    if not up_files:
        console.print(f"[yellow]migrations 目录为空：{migrations_dir}[/yellow]")
        return 0

    to_n: int | None = args.to
    confirm: bool = args.confirm

    conn = _connect(profile)
    try:
        _ensure_tracking_table(conn, profile)
        applied = _fetch_applied(conn)
    finally:
        conn.close()

    pending = [
        (seq, slug, path)
        for seq, slug, path in up_files
        if path.name not in applied
    ]
    if to_n is not None:
        pending = [(s, sl, p) for s, sl, p in pending if s <= to_n]

    if not pending:
        console.print("[green]Already up to date[/green] — 没有待应用的迁移。")
        return 0

    console.print(
        f"[bold]待应用 {len(pending)} 个迁移[/bold]"
        + (f"（截止到 seq ≤ {to_n}）" if to_n is not None else "")
        + ("  [dim][DRY-RUN 模式，加 --confirm 实际执行][/dim]" if not confirm else "")
    )

    # Show all pending files' content first.
    for seq, _slug, path in pending:
        _show_file_panel(path, direction="UP")

    if not confirm:
        console.print(
            "\n[bold yellow][DRY-RUN][/bold yellow] "
            "未应用任何迁移。加 [bold]--confirm[/bold] 实际执行。"
        )
        return 0

    # Actually apply.
    conn = _connect(profile)
    try:
        _ensure_tracking_table(conn, profile)
        for seq, _slug, path in pending:
            sql = path.read_text(encoding="utf-8")
            checksum = _sha256(sql)
            cur = conn.cursor()
            try:
                # Each migration wrapped in its own transaction.
                if _is_postgres(profile):
                    cur.execute("BEGIN")
                _execute_migration_sql(cur, profile, sql)
                cur.execute(
                    f"INSERT INTO {MIGRATIONS_TABLE} (filename, checksum) VALUES (%s, %s)",
                    (path.name, checksum),
                )
                conn.commit()
            except Exception as exc:
                conn.rollback()
                console.print(
                    f"\n[bold red]✗ 失败: {path.name}[/bold red]\n{exc}\n"
                    "已回滚本次事务。后续迁移未执行。"
                )
                return 1
            finally:
                cur.close()
            console.print(f"[green]✓ applied:[/green] {path.name}")
    finally:
        conn.close()

    console.print(f"\n[bold green]完成：应用了 {len(pending)} 个迁移。[/bold green]")
    return 0


def cmd_rollback(args: argparse.Namespace) -> int:
    """Roll back applied migrations in reverse order.

    - --to=N: roll back everything with sequence > N (down to and including N+1)
    - --to omitted: roll back ONLY the latest one
    """
    profile = get_profile(args.profile)
    migrations_dir = _migrations_dir(args.migrations_dir)
    up_files = _scan_up_files(migrations_dir)

    if not up_files:
        console.print(f"[yellow]migrations 目录为空：{migrations_dir}[/yellow]")
        return 0

    to_n: int | None = args.to
    confirm: bool = args.confirm

    conn = _connect(profile)
    try:
        _ensure_tracking_table(conn, profile)
        applied = _fetch_applied(conn)
    finally:
        conn.close()

    # Build a map seq → up_path for quick lookup of the matching .up.sql file.
    seq_to_up: dict[int, Path] = {seq: path for seq, _s, path in up_files}

    # Applied migrations, reverse-sorted by sequence.
    applied_pairs: list[tuple[int, Path]] = []
    for seq, _slug, path in sorted(up_files, key=lambda t: t[0], reverse=True):
        if path.name in applied:
            applied_pairs.append((seq, path))

    if not applied_pairs:
        console.print("[green]没有可回滚的迁移。[/green]")
        return 0

    # Decide which ones to roll back.
    targets: list[tuple[int, Path]] = []
    if to_n is None:
        # Only the latest.
        targets = applied_pairs[:1]
    else:
        # Everything with sequence > to_n.
        targets = [(s, p) for s, p in applied_pairs if s > to_n]

    if not targets:
        console.print(
            f"[green]无需回滚[/green]"
            + (f"（--to={to_n} 时没有 seq > {to_n} 的已应用迁移）" if to_n is not None else "")
        )
        return 0

    console.print(
        f"[bold]待回滚 {len(targets)} 个迁移[/bold]"
        + (f"（回滚至 seq={to_n}，含 {to_n + 1} 及之后）" if to_n is not None else "（仅最近一个）")
        + ("  [dim][DRY-RUN 模式，加 --confirm 实际执行][/dim]" if not confirm else "")
    )

    # Show .down.sql content for each target.
    for _seq, up_path in targets:
        down_path = _down_counterpart(up_path)
        if not down_path.is_file():
            console.print(
                f"[bold red]error: 找不到回滚文件 {down_path.name}（对应 {up_path.name}）。"
                " 未执行任何回滚。[/bold red]"
            )
            return 1
        _show_file_panel(down_path, direction="DOWN")

    if not confirm:
        console.print(
            "\n[bold yellow][DRY-RUN][/bold yellow] "
            "未回滚任何迁移。加 [bold]--confirm[/bold] 实际执行。"
        )
        return 0

    conn = _connect(profile)
    try:
        _ensure_tracking_table(conn, profile)
        for _seq, up_path in targets:
            down_path = _down_counterpart(up_path)
            sql = down_path.read_text(encoding="utf-8")
            cur = conn.cursor()
            try:
                if _is_postgres(profile):
                    cur.execute("BEGIN")
                _execute_migration_sql(cur, profile, sql)
                cur.execute(
                    f"DELETE FROM {MIGRATIONS_TABLE} WHERE filename = %s",
                    (up_path.name,),
                )
                conn.commit()
            except Exception as exc:
                conn.rollback()
                console.print(
                    f"\n[bold red]✗ 失败: {down_path.name}[/bold red]\n{exc}\n"
                    "已回滚本次事务。后续回滚未执行。"
                )
                return 1
            finally:
                cur.close()
            console.print(f"[green]✓ rolled back:[/green] {up_path.name}")
    finally:
        conn.close()

    console.print(f"\n[bold green]完成：回滚了 {len(targets)} 个迁移。[/bold green]")
    return 0


# -----------------------------------------------------------------------------
# Output helpers
# -----------------------------------------------------------------------------


def _show_file_panel(path: Path, direction: str) -> None:
    """Print a file's content in a rich Syntax panel."""
    content = path.read_text(encoding="utf-8")
    syntax = Syntax(
        content,
        "sql",
        theme="ansi_dark",
        line_numbers=False,
        word_wrap=True,
    )
    console.print(
        Panel(
            syntax,
            title=f"[bold]{direction}[/bold]: {path.name}",
            border_style="cyan",
            expand=False,
        )
    )


# -----------------------------------------------------------------------------
# Argparse wiring
# -----------------------------------------------------------------------------


def _build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="migrate.py",
        description="dbctl 轻量 migration 工具（alembic minimal）。",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    # create
    p_create = sub.add_parser("create", help="生成新的迁移文件对 (up.sql + down.sql)")
    p_create.add_argument("--profile", required=True, help="profile 名（仅写入文件头注释）")
    p_create.add_argument("description", help='迁移描述，例如 "create users table"')
    p_create.add_argument(
        "--migrations-dir",
        default="./migrations",
        help="迁移文件目录（默认 ./migrations）",
    )
    p_create.set_defaults(func=cmd_create)

    # status
    p_status = sub.add_parser("status", help="列出迁移文件及 APPLIED/PENDING 状态")
    p_status.add_argument("--profile", required=True, help="目标 profile 名")
    p_status.add_argument(
        "--migrations-dir",
        default="./migrations",
        help="迁移文件目录（默认 ./migrations）",
    )
    p_status.set_defaults(func=cmd_status)

    # up
    p_up = sub.add_parser("up", help="按顺序应用 pending 迁移")
    p_up.add_argument("--profile", required=True, help="目标 profile 名")
    p_up.add_argument("--to", type=int, default=None, help="只应用到 seq ≤ N 为止")
    p_up.add_argument(
        "--migrations-dir",
        default="./migrations",
        help="迁移文件目录（默认 ./migrations）",
    )
    p_up.add_argument("--confirm", action="store_true", help="实际执行（默认 dry-run）")
    p_up.set_defaults(func=cmd_up)

    # rollback
    p_rb = sub.add_parser("rollback", help="反序回滚已应用迁移")
    p_rb.add_argument("--profile", required=True, help="目标 profile 名")
    p_rb.add_argument(
        "--to",
        type=int,
        default=None,
        help="回滚至 seq=N（含 N+1 及之后），省略则只回滚最近一个",
    )
    p_rb.add_argument(
        "--migrations-dir",
        default="./migrations",
        help="迁移文件目录（默认 ./migrations）",
    )
    p_rb.add_argument("--confirm", action="store_true", help="实际执行（默认 dry-run）")
    p_rb.set_defaults(func=cmd_rollback)

    return parser


def main() -> None:
    parser = _build_parser()
    args = parser.parse_args()
    try:
        rc = args.func(args)
    except KeyboardInterrupt:
        err_console.print("\n[yellow]中断。[/yellow]")
        sys.exit(130)
    sys.exit(rc or 0)


if __name__ == "__main__":
    main()
