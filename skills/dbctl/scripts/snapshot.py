"""dbctl snapshot: schema 快照 + diff

子命令:
  take   --profile=<name> [--output=<dir>]        生成 schema-only 快照
  list   --profile=<name>                         列出某 profile 的历史快照
  diff   --from=<file> --to=<file>                比较两个快照文件
  diff   --profile-a=<p1> --profile-b=<p2>        比较两个 profile 当前 schema

调用:
  uv run --directory ~/.ccb-dev/skills/dbctl/scripts python snapshot.py <cmd> <args>
"""

from __future__ import annotations

import argparse
import difflib
import os
import re
import subprocess
import sys
from datetime import datetime
from pathlib import Path

import yaml
from rich.console import Console
from rich.panel import Panel
from rich.table import Table

# --------------------------------------------------------------------------- #
# 路径常量
# --------------------------------------------------------------------------- #

PROFILE_PATH = Path.home() / ".dbctl" / "profiles.yaml"
EXAMPLE_PROFILE_PATH = (
    Path(__file__).resolve().parent.parent / "profiles" / "profiles.example.yaml"
)
DEFAULT_SNAPSHOT_DIR = Path.home() / ".dbctl" / "snapshots"

ENV_VAR_PATTERN = re.compile(r"\$\{([A-Z_][A-Z0-9_]*)\}")

console = Console()
err_console = Console(stderr=True, style="red")

# --------------------------------------------------------------------------- #
# Profile 加载（自包含 — 不依赖其他脚本）
# --------------------------------------------------------------------------- #


def _resolve_profile_file() -> Path:
    """定位 profile YAML：~/.dbctl/profiles.yaml → fallback 到示例文件。"""
    if PROFILE_PATH.exists():
        return PROFILE_PATH
    err_console.print(
        f"[yellow]warn:[/yellow] 未找到 {PROFILE_PATH}，"
        f"使用示例 {EXAMPLE_PROFILE_PATH}"
    )
    return EXAMPLE_PROFILE_PATH


def _expand_env(value: str, profile_name: str) -> str:
    """展开 ${VAR} 形式的环境变量引用；缺失则报错退出。"""
    def _repl(match: re.Match) -> str:
        var_name = match.group(1)
        if var_name not in os.environ:
            err_console.print(
                f"error: profile '{profile_name}' 密码引用了未定义的环境变量 "
                f"${var_name}。请 export {var_name}=... 后重试。"
            )
            sys.exit(1)
        return os.environ[var_name]

    return ENV_VAR_PATTERN.sub(_repl, value)


def load_profile(name: str) -> dict:
    """加载并解析指定 profile，展开环境变量、校验必填字段。"""
    profile_file = _resolve_profile_file()
    try:
        data = yaml.safe_load(profile_file.read_text(encoding="utf-8"))
    except yaml.YAMLError as e:
        err_console.print(f"error: profile YAML 解析失败: {e}")
        sys.exit(1)

    profiles = (data or {}).get("profiles") or {}
    if name not in profiles:
        available = ", ".join(sorted(profiles.keys())) or "(空)"
        err_console.print(
            f"error: profile '{name}' 不存在。可用 profile: {available}"
        )
        sys.exit(1)

    profile = profiles[name]
    ptype = profile.get("type")
    if ptype not in ("postgres", "mysql"):
        err_console.print(
            f"error: profile '{name}' 的 type 必须是 postgres 或 mysql，"
            f"当前为: {ptype!r}"
        )
        sys.exit(1)

    # 展开 password 中的 ${VAR}
    pw = profile.get("password")
    if isinstance(pw, str) and pw:
        profile["password"] = _expand_env(pw, name)

    # tier=prod 且密码是明文（非 ${VAR}）→ 警告
    tier = profile.get("tier")
    if tier == "prod" and isinstance(pw, str) and pw and not ENV_VAR_PATTERN.fullmatch(pw):
        err_console.print(
            f"[yellow]warn:[/yellow] profile '{name}' tier=prod 但密码为明文，"
            "建议用 ${{ENV_VAR}} 引用。"
        )

    return profile


# --------------------------------------------------------------------------- #
# 快照文件名
# --------------------------------------------------------------------------- #


def _snapshot_filename(profile_name: str) -> str:
    ts = datetime.now().strftime("%Y%m%d_%H%M%S")
    return f"{profile_name}_{ts}.sql"


# --------------------------------------------------------------------------- #
# 调用 pg_dump / mysqldump
# --------------------------------------------------------------------------- #


def _dump_postgres(profile: dict, profile_name: str) -> str:
    """pg_dump --schema-only，密码通过 PGPASSWORD 环境变量传入。"""
    cmd = [
        "pg_dump",
        "--schema-only",
        "--no-owner",
        "--no-privileges",
        "-h", str(profile.get("host", "localhost")),
        "-p", str(profile.get("port", 5432)),
        "-U", str(profile.get("user", "")),
    ]
    db = profile.get("database")
    if db:
        cmd.append(db)

    extra_env: dict[str, str] = {}
    pw = profile.get("password")
    if pw:
        extra_env["PGPASSWORD"] = pw
    # sslmode 交给 PGSSLMODE（pg_dump 不直接认 --sslmode）
    sslmode = profile.get("sslmode")
    if sslmode:
        extra_env["PGSSLMODE"] = sslmode

    return _run_dump(cmd, extra_env, "pg_dump", "postgres", profile_name)


def _dump_mysql(profile: dict, profile_name: str) -> str:
    """mysqldump --no-data，密码通过 MYSQL_PWD 环境变量传入。"""
    cmd = [
        "mysqldump",
        "--no-data",
        "--skip-comments",
        "--routines",
        "--triggers",
        "-h", str(profile.get("host", "localhost")),
        "-P", str(profile.get("port", 3306)),
        "-u", str(profile.get("user", "")),
    ]
    db = profile.get("database")
    if db:
        cmd.append(db)

    extra_env: dict[str, str] = {}
    pw = profile.get("password")
    if pw:
        extra_env["MYSQL_PWD"] = pw

    return _run_dump(cmd, extra_env, "mysqldump", "mysql", profile_name)


def _run_dump(
    cmd: list[str],
    extra_env: dict[str, str],
    bin_name: str,
    db_type: str,
    profile_name: str,
) -> str:
    """统一执行 dump 命令：捕获 stdout（schema）和 stderr（错误）。"""
    try:
        result = subprocess.run(
            cmd,
            env={**os.environ, **extra_env},
            capture_output=True,
            text=True,
            check=False,
        )
    except FileNotFoundError:
        install_hint = (
            "brew install postgres" if db_type == "postgres" else "brew install mysql-client"
        )
        err_console.print(
            f"error: 未找到 {bin_name}。请先安装: {install_hint}"
        )
        sys.exit(2)

    if result.returncode != 0:
        err_console.print(
            f"error: {bin_name} 失败 (exit={result.returncode}) "
            f"for profile '{profile_name}':\n{result.stderr.strip()}"
        )
        sys.exit(1)

    # mysqldump 有时把 warning 输出到 stderr（例如 Using a password on CLI），
    # 但我们没用 CLI 传密码；stderr 仍可能有非致命 warning，仅在非空时提示。
    if result.stderr.strip():
        err_console.print(
            f"[dim]{bin_name} stderr: {result.stderr.strip()}[/dim]"
        )

    return result.stdout


# --------------------------------------------------------------------------- #
# 子命令实现
# --------------------------------------------------------------------------- #


def cmd_take(args: argparse.Namespace) -> int:
    profile_name: str = args.profile
    profile = load_profile(profile_name)

    out_dir = Path(args.output) if args.output else DEFAULT_SNAPSHOT_DIR
    out_dir.mkdir(parents=True, exist_ok=True)

    filename = _snapshot_filename(profile_name)
    out_path = out_dir / filename

    ptype = profile["type"]
    if ptype == "postgres":
        schema_sql = _dump_postgres(profile, profile_name)
    else:
        schema_sql = _dump_mysql(profile, profile_name)

    out_path.write_text(schema_sql, encoding="utf-8")
    console.print(f"[green]✓ snapshot saved:[/green] {out_path}")
    return 0


def cmd_list(args: argparse.Namespace) -> int:
    profile_name: str = args.profile
    # 只是为了校验 profile 存在（不强制 dump）
    load_profile(profile_name)

    if not DEFAULT_SNAPSHOT_DIR.exists():
        console.print(
            f"[dim]快照目录 {DEFAULT_SNAPSHOT_DIR} 不存在，尚无快照。[/dim]"
        )
        return 0

    pattern = f"{profile_name}_*.sql"
    files = sorted(DEFAULT_SNAPSHOT_DIR.glob(pattern), reverse=True)
    if not files:
        console.print(
            f"[dim]未找到 profile '{profile_name}' 的快照"
            f"（匹配 {DEFAULT_SNAPSHOT_DIR}/{pattern}）。[/dim]"
        )
        return 0

    table = Table(
        title=f"profile '{profile_name}' 的快照（{DEFAULT_SNAPSHOT_DIR}）",
        show_lines=False,
    )
    table.add_column("filename", style="cyan", no_wrap=True)
    table.add_column("size", justify="right", style="magenta")
    table.add_column("mtime", style="green")

    for f in files:
        stat = f.stat()
        size = _format_size(stat.st_size)
        mtime = datetime.fromtimestamp(stat.st_mtime).strftime("%Y-%m-%d %H:%M:%S")
        table.add_row(f.name, size, mtime)

    console.print(table)
    return 0


def _format_size(n: int) -> str:
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024:
            return f"{n:.1f} {unit}" if unit != "B" else f"{n} B"
        n /= 1024
    return f"{n:.1f} TB"


def _normalize_for_diff(text: str) -> list[str]:
    """Normalize dump text for diff: strip PG 16.5+ \\restrict/\\unrestrict random tokens.

    pg_dump 16.5+ emits `\\restrict <random64chars>` and matching `\\unrestrict <same>`
    as psql meta-commands for security. The token differs on every run, causing
    false-positive diffs. Strip these lines so only real schema changes show up.
    Also strip the surrounding blank lines to keep diff clean.
    """
    lines = text.splitlines(keepends=True)
    return [
        line for line in lines
        if not line.lstrip().startswith((("\\restrict ", "\\unrestrict ")))
    ]


def _print_diff(from_text: str, to_text: str, from_label: str, to_label: str) -> None:
    """生成统一 diff；TTY 下用 rich 上色。"""
    from_lines = _normalize_for_diff(from_text)
    to_lines = _normalize_for_diff(to_text)
    diff_lines = list(
        difflib.unified_diff(
            from_lines,
            to_lines,
            fromfile=from_label,
            tofile=to_label,
        )
    )

    if not diff_lines:
        console.print("[green]无差异。两个快照完全相同。[/green]")
        return

    if console.is_terminal:
        # Rich 上色：+ 绿、- 红、@@ 青、文件头 黄
        for line in "".join(diff_lines).splitlines():
            if line.startswith("+++") or line.startswith("---"):
                console.print(line, style="yellow")
            elif line.startswith("@@"):
                console.print(line, style="cyan")
            elif line.startswith("+"):
                console.print(line, style="green")
            elif line.startswith("-"):
                console.print(line, style="red")
            else:
                console.print(line)
    else:
        # 非 TTY（管道/重定向）：纯文本，无颜色
        sys.stdout.write("".join(diff_lines))


def cmd_diff(args: argparse.Namespace) -> int:
    # argparse 把 --from 存到 attribute "from"，但 from 是 Python 关键字，
    # 必须用 getattr 访问。
    from_val = getattr(args, "from")
    to_val = getattr(args, "to")

    # 模式 1：--from / --to
    if from_val or to_val:
        if not (from_val and to_val):
            err_console.print("error: --from 和 --to 必须同时提供")
            return 1
        from_path = Path(from_val)
        to_path = Path(to_val)
        for p in (from_path, to_path):
            if not p.exists():
                err_console.print(f"error: 文件不存在: {p}")
                return 1
        from_text = from_path.read_text(encoding="utf-8")
        to_text = to_path.read_text(encoding="utf-8")
        _print_diff(from_text, to_text, from_val, to_val)
        return 0

    # 模式 2：--profile-a / --profile-b
    if args.profile_a or args.profile_b:
        if not (args.profile_a and args.profile_b):
            err_console.print("error: --profile-a 和 --profile-b 必须同时提供")
            return 1

        pa_name, pb_name = args.profile_a, args.profile_b
        pa = load_profile(pa_name)
        pb = load_profile(pb_name)

        ts = datetime.now().strftime("%Y%m%d_%H%M%S")
        tmp_dir = Path("/tmp")
        pa_file = tmp_dir / f"{pa_name}_{ts}.sql"
        pb_file = tmp_dir / f"{pb_name}_{ts}.sql"

        try:
            console.print(f"[dim]正在对 '{pa_name}' 生成临时快照...[/dim]")
            pa_sql = _dump_for_profile(pa, pa_name)
            console.print(f"[dim]正在对 '{pb_name}' 生成临时快照...[/dim]")
            pb_sql = _dump_for_profile(pb, pb_name)

            if args.keep_temps:
                pa_file.write_text(pa_sql, encoding="utf-8")
                pb_file.write_text(pb_sql, encoding="utf-8")
                err_console.print(
                    f"[dim]临时快照已保留: {pa_file}, {pb_file}[/dim]"
                )

            _print_diff(pa_sql, pb_sql, str(pa_file), str(pb_file))
            return 0
        finally:
            if not args.keep_temps:
                for f in (pa_file, pb_file):
                    if f.exists():
                        f.unlink()

    err_console.print(
        "error: diff 需要参数。用法:\n"
        "  snapshot.py diff --from=<file> --to=<file>\n"
        "  snapshot.py diff --profile-a=<p1> --profile-b=<p2> [--keep-temps]"
    )
    return 1


def _dump_for_profile(profile: dict, profile_name: str) -> str:
    """根据 profile.type 分派到对应 dump。"""
    if profile["type"] == "postgres":
        return _dump_postgres(profile, profile_name)
    return _dump_mysql(profile, profile_name)


# --------------------------------------------------------------------------- #
# argparse
# --------------------------------------------------------------------------- #


def _build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="snapshot.py",
        description="dbctl schema 快照与 diff（pg_dump --schema-only / mysqldump --no-data）",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    # take
    p_take = sub.add_parser("take", help="生成 schema-only 快照")
    p_take.add_argument("--profile", required=True, help="profile 名称")
    p_take.add_argument(
        "--output",
        help=f"输出目录（默认 {DEFAULT_SNAPSHOT_DIR}）",
    )
    p_take.set_defaults(func=cmd_take)

    # list
    p_list = sub.add_parser("list", help="列出 profile 的历史快照")
    p_list.add_argument("--profile", required=True, help="profile 名称")
    p_list.set_defaults(func=cmd_list)

    # diff（两种互斥模式）
    p_diff = sub.add_parser(
        "diff",
        help="对比两个快照文件（--from/--to）或两个 profile 的当前 schema（--profile-a/--profile-b）",
    )
    p_diff.add_argument("--from", dest="from", help="旧快照文件路径")
    p_diff.add_argument("--to", dest="to", help="新快照文件路径")
    p_diff.add_argument("--profile-a", help="对比模式：profile A")
    p_diff.add_argument("--profile-b", help="对比模式：profile B")
    p_diff.add_argument(
        "--keep-temps",
        action="store_true",
        help="对比模式下保留 /tmp 临时快照",
    )
    p_diff.set_defaults(func=cmd_diff)

    return parser


def main() -> None:
    parser = _build_parser()
    args = parser.parse_args()
    rc = args.func(args)
    sys.exit(rc)


if __name__ == "__main__":
    main()
