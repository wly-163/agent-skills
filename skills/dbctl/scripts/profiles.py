"""profiles.py — dbctl profile loader, lister, tester, and connection-string generator.

Self-contained: duplicates the profile loader used by the other dbctl scripts
(safety/snapshot/migrate). Do not import from any sibling module.

Usage:
    uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py list
    uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py show <name> [--reveal]
    uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py test <name>
    uv run --directory ~/.ccb-dev/skills/dbctl/scripts python profiles.py connstr <name> [--format=uri|env|mysql-opts]
"""

from __future__ import annotations

import argparse
import os
import re
import sys
import time
from pathlib import Path
from typing import Any
from urllib.parse import quote_plus

import yaml

# rich is used for human-friendly tables/colors. Keep JSON output plain (no rich).
from rich.console import Console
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

    # If there are ${VAR} substrings but not the full string, still substitute.
    def _sub(m: re.Match[str]) -> str:
        name = m.group(1)
        v = os.environ.get(name)
        if v is None:
            raise SystemExit(
                f"error: profile '{profile_name}' 引用了未设置的环境变量 ${name}。"
            )
        return v

    return ENV_VAR_PATTERN.sub(_sub, raw)


def _warn_prod_literal_password(profile_name: str, password: str | None, tier: str) -> None:
    """Emit stderr warning when prod tier has a literal (non-${ENV}) password."""
    if tier != "prod":
        return
    if password is None:
        return
    # If it came from ${ENV_VAR} interpolation we've already replaced it; we can't
    # tell here, so we only warn on profiles whose raw value was a literal. This
    # check is done by the caller before interpolation. Kept here for symmetry;
    # callers pass the already-resolved password, so we detect literal by absence
    # of env-var pattern in the raw (handled in load_profiles).
    # No-op when called with resolved value.
    return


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

        # Validate required fields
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

        # Resolve password + warn on prod-literal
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
# Masking helpers
# -----------------------------------------------------------------------------


def _mask(password: str | None) -> str:
    """Mask a password for display. None -> '<none>'."""
    if password is None:
        return "<none>"
    if not password:
        return "<empty>"
    return "*" * max(len(password), 4)


# -----------------------------------------------------------------------------
# Subcommands
# -----------------------------------------------------------------------------


def cmd_list(_args: argparse.Namespace) -> int:
    profiles, _ = load_profiles()
    if not profiles:
        console.print("[yellow]没有配置任何 profile。[/yellow]")
        return 0

    table = Table(title="dbctl profiles", show_lines=False)
    table.add_column("name", style="bold cyan", no_wrap=True)
    table.add_column("type")
    table.add_column("tier", style="magenta")
    table.add_column("host")
    table.add_column("port", justify="right")
    table.add_column("database")
    table.add_column("password", style="dim")

    for name in sorted(profiles.keys()):
        p = profiles[name]
        table.add_row(
            name,
            str(p.get("type", "")),
            str(p.get("tier", "")),
            str(p.get("host", "")),
            str(p.get("port", "")),
            str(p.get("database") or "<null>"),
            _mask(p.get("password")),
        )
    console.print(table)
    return 0


def cmd_show(args: argparse.Namespace) -> int:
    name = args.name
    p = get_profile(name)

    table = Table(title=f"profile: {name}", show_header=False, box=None)
    table.add_column("key", style="bold")
    table.add_column("value")

    pw = p.get("password")
    pw_display = pw if (args.reveal and pw is not None) else _mask(pw)

    rows = [
        ("type", p.get("type", "")),
        ("tier", p.get("tier", "")),
        ("host", p.get("host", "")),
        ("port", p.get("port", "")),
        ("user", p.get("user", "")),
        ("password", pw_display),
        ("database", p.get("database") if p.get("database") is not None else "<null>"),
    ]
    if p.get("type") == "postgres":
        rows.append(("sslmode", p.get("sslmode", "prefer")))
    if p.get("type") == "mysql":
        rows.append(("charset", p.get("charset", "utf8mb4")))

    for k, v in rows:
        table.add_row(str(k), str(v))

    console.print(table)

    if args.reveal:
        err_console.print(
            "[bold red]注意：密码已明文显示，请勿粘贴到截图/日志/聊天中。[/bold red]"
        )
    else:
        console.print("[dim]提示：使用 --reveal 查看明文密码。[/dim]")
    return 0


def cmd_test(args: argparse.Namespace) -> int:
    name = args.name
    p = get_profile(name)

    ptype = p["type"]
    host = p.get("host")
    port = p.get("port")
    user = p.get("user")
    password = p.get("password")
    database = p.get("database")

    if not host or not user:
        err_console.print(f"[red]error: profile '{name}' 缺少 host 或 user[/red]")
        return 1

    console.print(f"[cyan]测试连接 {name} ({ptype}, {host}:{port}) ...[/cyan]")
    t0 = time.perf_counter()
    try:
        if ptype == "postgres":
            _test_postgres(host, port, user, password, database, p.get("sslmode", "prefer"))
        elif ptype == "mysql":
            _test_mysql(host, port, user, password, database, p.get("charset", "utf8mb4"))
        else:
            err_console.print(f"[red]error: 未知 type='{ptype}'[/red]")
            return 1
    except Exception as exc:  # noqa: BLE001 — we want to surface any connect error
        dt_ms = (time.perf_counter() - t0) * 1000
        err_console.print(
            f"[red]\u2717 连接失败 ({dt_ms:.0f}ms): {type(exc).__name__}: {exc}[/red]"
        )
        return 1

    dt_ms = (time.perf_counter() - t0) * 1000
    console.print(
        f"[green]\u2713 连接成功 ({dt_ms:.0f}ms) — {ptype} {host}:{port}"
        + (f"/{database}" if database else "")
        + "[/green]"
    )
    return 0


def _test_postgres(
    host: str,
    port: Any,
    user: str,
    password: str | None,
    database: str | None,
    sslmode: str,
) -> None:
    # Import inside the function so `list`/`show`/`connstr` don't require psycopg.
    import psycopg

    kwargs: dict[str, Any] = {
        "host": host,
        "port": int(port) if port else 5432,
        "user": user,
        "sslmode": sslmode,
    }
    if password is not None:
        kwargs["password"] = password
    if database:
        kwargs["dbname"] = database
    # psycopg 3 connect is context-manager-friendly.
    with psycopg.connect(**kwargs) as conn:  # type: ignore[arg-type]
        with conn.cursor() as cur:
            cur.execute("SELECT 1")
            cur.fetchone()


def _test_mysql(
    host: str,
    port: Any,
    user: str,
    password: str | None,
    database: str | None,
    charset: str,
) -> None:
    import pymysql

    kwargs: dict[str, Any] = {
        "host": host,
        "port": int(port) if port else 3306,
        "user": user,
        "charset": charset,
        "connect_timeout": 10,
    }
    if password is not None:
        kwargs["password"] = password
    if database:
        kwargs["database"] = database
    conn = pymysql.connect(**kwargs)
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT 1")
            cur.fetchone()
    finally:
        conn.close()


def cmd_connstr(args: argparse.Namespace) -> int:
    name = args.name
    fmt = args.format
    p = get_profile(name)

    ptype = p["type"]
    if fmt == "env" and ptype != "postgres":
        err_console.print(
            f"[red]error: --format=env 仅适用于 postgres，当前 profile 是 {ptype}[/red]"
        )
        return 1
    if fmt == "mysql-opts" and ptype != "mysql":
        err_console.print(
            f"[red]error: --format=mysql-opts 仅适用于 mysql，当前 profile 是 {ptype}[/red]"
        )
        return 1

    if ptype == "postgres":
        _print_pg(p, fmt)
    else:
        _print_mysql(p, fmt)
    return 0


def _print_pg(p: dict[str, Any], fmt: str) -> None:
    host = p.get("host", "")
    port = p.get("port", 5432)
    user = p.get("user", "")
    password: str | None = p.get("password")
    database = p.get("database")
    sslmode = p.get("sslmode", "prefer")

    if fmt == "env":
        lines = [
            f"PGHOST={host}",
            f"PGPORT={port}",
            f"PGUSER={user}",
            f"PGPASSWORD={password if password is not None else ''}",
        ]
        if database:
            lines.append(f"PGDATABASE={database}")
        # Bare output so it can be `eval`'d if needed.
        sys.stdout.write("\n".join(lines) + "\n")
        return

    # default: uri
    auth = quote_plus(user)
    if password is not None:
        auth = f"{quote_plus(user)}:{quote_plus(password)}"
    uri = f"postgresql://{auth}@{host}:{port}"
    if database:
        uri += f"/{quote_plus(database)}"
    uri += f"?sslmode={sslmode}"
    sys.stdout.write(uri + "\n")


def _print_mysql(p: dict[str, Any], fmt: str) -> None:
    host = p.get("host", "")
    port = p.get("port", 3306)
    user = p.get("user", "")
    password: str | None = p.get("password")
    database = p.get("database")

    if fmt == "mysql-opts":
        parts = [
            f"--host={host}",
            f"--port={port}",
            f"--user={user}",
        ]
        if password is not None:
            # quote for shell safety if needed; bare form is fine for $()-subst
            parts.append(f"--password={password}")
        if database:
            parts.append(f"--database={database}")
        sys.stdout.write(" ".join(parts) + "\n")
        return

    # default: uri
    auth = quote_plus(user)
    if password is not None:
        auth = f"{quote_plus(user)}:{quote_plus(password)}"
    uri = f"mysql://{auth}@{host}:{port}"
    if database:
        uri += f"/{quote_plus(database)}"
    sys.stdout.write(uri + "\n")


# -----------------------------------------------------------------------------
# argparse wiring
# -----------------------------------------------------------------------------


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="profiles.py",
        description="dbctl profile 管理：list / show / test / connstr",
    )
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_list = sub.add_parser("list", help="列出所有 profile（密码隐藏）")
    p_list.set_defaults(func=cmd_list)

    p_show = sub.add_parser("show", help="显示某个 profile 的详情")
    p_show.add_argument("name", help="profile 名")
    p_show.add_argument(
        "--reveal", action="store_true", help="显示明文密码（默认打码）"
    )
    p_show.set_defaults(func=cmd_show)

    p_test = sub.add_parser("test", help="连接测试")
    p_test.add_argument("name", help="profile 名")
    p_test.set_defaults(func=cmd_test)

    p_connstr = sub.add_parser(
        "connstr",
        help="输出原生 CLI 可用的连接串（默认 uri 形式，直接 $(...) 替换）",
    )
    p_connstr.add_argument("name", help="profile 名")
    p_connstr.add_argument(
        "--format",
        choices=["uri", "env", "mysql-opts"],
        default="uri",
        help="uri（默认）/ env（仅 PG，PGHOST=... 形式）/ mysql-opts（仅 MySQL，--host=... 形式）",
    )
    p_connstr.set_defaults(func=cmd_connstr)

    return parser


def main() -> None:
    parser = build_parser()
    args = parser.parse_args()
    try:
        rc = args.func(args)
    except SystemExit:
        raise
    except KeyboardInterrupt:
        err_console.print("\n[yellow]中断。[/yellow]")
        rc = 130
    sys.exit(rc or 0)


if __name__ == "__main__":
    main()
