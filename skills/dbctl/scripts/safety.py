"""dbctl safety.py — write-operation dry-run risk analysis.

Reads SQL from stdin, outputs a JSON risk analysis to stdout. Designed to be
fully self-contained (no shared core module): the profile loader logic is
duplicated intentionally so this script can be invoked standalone via uv.

Usage:
    echo "<sql>" | uv run --directory ~/.ccb-dev/skills/dbctl/scripts \
        python safety.py analyze --profile=<name>
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from typing import Any

import sqlparse
import yaml
from sqlparse import tokens as T
from sqlparse.sql import Identifier, IdentifierList

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
EXAMPLE_PROFILES = os.path.join(
    os.path.dirname(SCRIPT_DIR), "profiles", "profiles.example.yaml"
)
USER_PROFILES = os.path.expanduser("~/.dbctl/profiles.yaml")

# ${VAR} env-var reference pattern in profile passwords.
ENV_VAR_RE = re.compile(r"\$\{([A-Z_][A-Z0-9_]*)\}")
# WHERE clause detector (case-insensitive, word-boundary).
WHERE_RE = re.compile(r"\bWHERE\b", re.IGNORECASE)
# Statement splitter for multi-statement detection (rough).
STMT_SPLIT_RE = re.compile(r";\s*", re.IGNORECASE)

# Keywords that introduce table references in DML/DDL.
TABLE_INTRO_KEYWORDS = {
    "FROM",
    "INTO",
    "UPDATE",
    "TABLE",
    "INDEX",
    "JOIN",
}

# Operations that are always destructive (data loss).
DESTRUCTIVE_OPS = {"DROP", "TRUNCATE"}

# ---------------------------------------------------------------------------
# Profile loader (duplicated per design — scripts are intentionally independent)
# ---------------------------------------------------------------------------


def _resolve_env_vars(value: Any, field_name: str) -> Any:
    """Replace ${VAR} references in a string with environment variable values.

    Missing env var -> print to stderr and exit(1) with a clear message.
    """
    if not isinstance(value, str):
        return value
    matches = ENV_VAR_RE.findall(value)
    if not matches:
        return value
    resolved = value
    for var_name in matches:
        env_val = os.environ.get(var_name)
        if env_val is None:
            sys.stderr.write(
                f"[dbctl] 错误：profile 字段 {field_name} 引用了未设置的环境变量 "
                f"${var_name}。请先 export {var_name}=... 再运行。\n"
            )
            sys.exit(1)
        resolved = resolved.replace("${" + var_name + "}", env_val)
    return resolved


def load_profile(name: str) -> dict[str, Any]:
    """Load a single profile by name, resolving env vars and warning on prod
    literal-password usage. Returns the profile dict (augmented with 'name').
    """
    path = USER_PROFILES
    if not os.path.exists(path):
        sys.stderr.write(
            f"[dbctl] 警告：未找到 {USER_PROFILES}，回退到示例配置 {EXAMPLE_PROFILES}\n"
            f"[dbctl] 建议执行：cp {EXAMPLE_PROFILES} {USER_PROFILES} 后按需修改。\n"
        )
        path = EXAMPLE_PROFILES

    with open(path, "r", encoding="utf-8") as fh:
        data = yaml.safe_load(fh) or {}

    profiles = data.get("profiles") or {}
    if name not in profiles:
        available = ", ".join(sorted(profiles.keys())) or "(无)"
        sys.stderr.write(
            f"[dbctl] 错误：profile '{name}' 不存在。可用 profile: {available}\n"
        )
        sys.exit(1)

    profile = dict(profiles[name])
    profile["name"] = name

    # Resolve ${VAR} in password.
    pwd = profile.get("password")
    profile["password"] = _resolve_env_vars(pwd, f"profiles.{name}.password")

    # Warn on prod tier with a literal (non-env-var) password.
    tier = str(profile.get("tier", "")).lower()
    if (
        tier == "prod"
        and isinstance(pwd, str)
        and pwd
        and not ENV_VAR_RE.search(pwd)
    ):
        sys.stderr.write(
            f"[dbctl] 警告：profile '{name}' 的 tier=prod 但 password 是明文。"
            f"建议改为 ${ENV_VAR} 引用环境变量。\n"
        )

    return profile


# ---------------------------------------------------------------------------
# SQL parsing helpers
# ---------------------------------------------------------------------------


def _split_first_statement(raw_sql: str) -> tuple[str, bool]:
    """Return (first_statement_sql, has_multiple).

    We use sqlparse.split to correctly handle quoted semicolons. Trailing
    semicolons are stripped from the returned first statement so it can be
    safely wrapped in EXPLAIN later.
    """
    parts = [p.strip() for p in sqlparse.split(raw_sql) if p.strip()]
    if not parts:
        return "", False
    first = parts[0].rstrip(";").strip()
    return first, len(parts) > 1


def _classify_operation(parsed_stmt: sqlparse.sql.Statement) -> str:
    """Map a parsed statement to a canonical operation label."""
    stmt_type = (parsed_stmt.get_type() or "").upper()

    # sqlparse.get_type() already returns SELECT/INSERT/UPDATE/DELETE/CREATE/
    # ALTER/DROP/UNKNOWN for most cases. GRANT/REVOKE/TRUNCATE may come back
    # as UNKNOWN, so we do a keyword scan as a fallback.
    if stmt_type in {
        "SELECT",
        "INSERT",
        "UPDATE",
        "DELETE",
        "CREATE",
        "ALTER",
        "DROP",
    }:
        return stmt_type

    # Fallback: scan the first few significant tokens.
    for tok in parsed_stmt.flatten():
        if tok.ttype in (T.Keyword.DML, T.Keyword.DDL) and tok.value:
            upper = tok.value.upper()
            if upper in {
                "SELECT",
                "INSERT",
                "UPDATE",
                "DELETE",
                "CREATE",
                "ALTER",
                "DROP",
                "TRUNCATE",
                "GRANT",
                "REVOKE",
                "MERGE",
            }:
                return upper
        # Only consider leading tokens; bail at first identifier to limit cost.
        if tok.ttype is not T.Whitespace and tok.ttype is not T.Comment:
            pass

    # Direct keyword check for operations sqlparse doesn't categorize.
    first_keyword = _first_keyword(parsed_stmt)
    if first_keyword in {
        "TRUNCATE",
        "GRANT",
        "REVOKE",
        "MERGE",
        "WITH",
    }:
        if first_keyword == "WITH":
            # WITH ... SELECT is a read; we resolve to SELECT downstream.
            return "SELECT"
        return first_keyword

    return "OTHER"


def _first_keyword(stmt: sqlparse.sql.Statement) -> str:
    """Return the uppercased first non-whitespace/comment keyword-ish token."""
    for tok in stmt.flatten():
        if tok.ttype in (T.Whitespace, T.Comment, T.Comment.Single, T.Newline):
            continue
        val = tok.value.strip()
        if val:
            return val.upper()
    return ""


def _extract_tables(parsed_stmt: sqlparse.sql.Statement, operation: str) -> list[str]:
    """Walk the token tree and extract table identifiers.

    Heuristic: collect Identifier / IdentifierList children that appear right
    after FROM/INTO/UPDATE/TABLE/INDEX/JOIN keywords. De-dupes while preserving
    order.
    """
    tables: list[str] = []
    seen: set[str] = set()

    flat = parsed_stmt.tokens

    def _add_identifier(id_tok: Any) -> None:
        # IdentifierList contains multiple Identifiers.
        if isinstance(id_tok, IdentifierList):
            for sub in id_tok.get_identifiers():
                _add_identifier(sub)
            return
        if isinstance(id_tok, Identifier):
            # Use the real name (handle aliases like "t1 AS a").
            name = id_tok.get_real_name()
            if name and name not in seen:
                # Skip CTE / function-like names.
                if name.upper() not in {"SELECT", "WHERE"}:
                    seen.add(name)
                    tables.append(name)
            return
        # Bare-name token (Name or Keyword as table).
        if id_tok.ttype is T.Name:
            val = id_tok.value.strip().strip('"').strip("`")
            if val and val not in seen and val.upper() not in TABLE_INTRO_KEYWORDS:
                seen.add(val)
                tables.append(val)

    i = 0
    tokens = list(flat)
    while i < len(tokens):
        tok = tokens[i]
        up = tok.value.upper().strip() if isinstance(tok.value, str) else ""
        if up in TABLE_INTRO_KEYWORDS or (up == "JOIN" and operation == "SELECT"):
            # Find the next meaningful token.
            j = i + 1
            while j < len(tokens) and tokens[j].ttype in (
                T.Whitespace,
                T.Newline,
                T.Comment,
                T.Comment.Single,
            ):
                j += 1
            if j < len(tokens):
                _add_identifier(tokens[j])
            i = j
            continue
        i += 1

    return tables


def _has_where_clause(sql: str) -> bool:
    return bool(WHERE_RE.search(sql))


def _has_insert_select(parsed_stmt: sqlparse.sql.Statement) -> bool:
    """Detect INSERT ... SELECT (vs INSERT ... VALUES)."""
    flat_upper = parsed_stmt.flatten()
    saw_insert = False
    saw_select = False
    for tok in flat_upper:
        v = tok.value.upper()
        if v == "INSERT":
            saw_insert = True
        if saw_insert and v == "SELECT":
            saw_select = True
            break
    return saw_insert and saw_select


def _has_drop_column(parsed_stmt: sqlparse.sql.Statement) -> bool:
    """Detect ALTER TABLE ... DROP COLUMN in an ALTER statement."""
    text = str(parsed_stmt).upper()
    return "DROP COLUMN" in text or "DROP" in text and "COLUMN" in text


# ---------------------------------------------------------------------------
# DB EXPLAIN (best-effort row estimate)
# ---------------------------------------------------------------------------


def _explain_rows_pg(profile: dict[str, Any], sql: str) -> tuple[int | None, str, list[str]]:
    """Run EXPLAIN (FORMAT JSON) on PG and sum top-level plan rows.

    Returns (row_count_or_None, method, notes).
    """
    notes: list[str] = []
    try:
        import psycopg  # type: ignore
    except ImportError:
        return None, "n/a", ["psycopg 不可用，无法运行 EXPLAIN"]

    connect_kwargs: dict[str, Any] = {
        "host": profile.get("host", "localhost"),
        "port": int(profile.get("port", 5432)),
        "user": profile.get("user", ""),
        "dbname": profile.get("database") or "postgres",
        "connect_timeout": 5,
    }
    pwd = profile.get("password")
    if pwd is not None:
        connect_kwargs["password"] = pwd
    sslmode = profile.get("sslmode")
    if sslmode:
        connect_kwargs["sslmode"] = sslmode

    try:
        with psycopg.connect(**connect_kwargs) as conn:  # type: ignore[arg-type]
            with conn.cursor() as cur:
                cur.execute("EXPLAIN (FORMAT JSON) " + sql)
                row = cur.fetchone()
                if not row:
                    return None, "n/a", notes + ["EXPLAIN 未返回行"]
                plan_data = row[0]
                # plan_data is a list of dicts (JSON array). Sum top-level Rows.
                total = 0
                if isinstance(plan_data, list):
                    for plan_obj in plan_data:
                        if isinstance(plan_obj, dict):
                            p = plan_obj.get("Plan") or {}
                            total += int(p.get("Rows") or 0)
                elif isinstance(plan_data, dict):
                    p = plan_data.get("Plan") or {}
                    total += int(p.get("Rows") or 0)
                return total, "explain", notes
    except Exception as exc:  # noqa: BLE001 — never crash the analyzer
        notes.append(f"EXPLAIN 失败（连接/权限）：{type(exc).__name__}: {exc}")
        return None, "n/a", notes


def _explain_rows_mysql(profile: dict[str, Any], sql: str) -> tuple[int | None, str, list[str]]:
    """Run EXPLAIN on MySQL and sum the `rows` column.

    Returns (row_count_or_None, method, notes).
    """
    notes: list[str] = []
    try:
        import pymysql  # type: ignore
    except ImportError:
        return None, "n/a", ["pymysql 不可用，无法运行 EXPLAIN"]

    connect_kwargs: dict[str, Any] = {
        "host": profile.get("host", "localhost"),
        "port": int(profile.get("port", 3306)),
        "user": profile.get("user", ""),
        "connect_timeout": 5,
        "charset": profile.get("charset", "utf8mb4"),
    }
    db = profile.get("database")
    if db:
        connect_kwargs["database"] = db
    pwd = profile.get("password")
    if pwd is not None:
        connect_kwargs["password"] = pwd

    try:
        conn = pymysql.connect(**connect_kwargs)  # type: ignore[arg-type]
    except Exception as exc:  # noqa: BLE001
        notes.append(f"EXPLAIN 失败（连接/权限）：{type(exc).__name__}: {exc}")
        return None, "n/a", notes

    try:
        with conn.cursor() as cur:
            cur.execute("EXPLAIN " + sql)
            rows = cur.fetchall()
            total = 0
            for r in rows:
                # MySQL EXPLAIN columns: id, select_type, table, type, possible_keys,
                # key, key_len, ref, rows, Extra. We try both dict and tuple shapes.
                if isinstance(r, dict):
                    total += int(r.get("rows") or 0)
                elif isinstance(r, (tuple, list)) and len(r) >= 9:
                    total += int(r[8] or 0)
            return total, "explain", notes
    except Exception as exc:  # noqa: BLE001
        notes.append(f"EXPLAIN 失败（执行）：{type(exc).__name__}: {exc}")
        return None, "n/a", notes
    finally:
        try:
            conn.close()
        except Exception:
            pass


def _estimate_rows(
    profile: dict[str, Any],
    sql: str,
    operation: str,
    needs_explain: bool,
) -> tuple[int | None, str, list[str]]:
    """Decide whether to run EXPLAIN and dispatch to PG or MySQL."""
    if not needs_explain:
        return None, "n/a", []
    db_type = str(profile.get("type", "")).lower()
    if db_type == "postgres":
        return _explain_rows_pg(profile, sql)
    if db_type in {"mysql", "mariadb"}:
        return _explain_rows_mysql(profile, sql)
    return None, "n/a", [f"未知 type={db_type}，无法运行 EXPLAIN"]


# ---------------------------------------------------------------------------
# Risk classification core
# ---------------------------------------------------------------------------


def analyze_sql(raw_sql: str, profile: dict[str, Any]) -> dict[str, Any]:
    """Build the full risk-analysis result dict for the given SQL."""
    notes: list[str] = []
    tier = str(profile.get("tier", "dev")).lower()
    profile_name = str(profile.get("name", ""))

    # Default skeleton with deterministic key order.
    result: dict[str, Any] = {
        "risk": "medium",
        "operation": "OTHER",
        "is_write": True,
        "affected_tables": [],
        "has_where_clause": None,
        "estimated_rows": None,
        "row_estimate_method": "n/a",
        "rollback_available": True,
        "rollback_hint": "",
        "needs_backup": False,
        "tier": tier,
        "tier_warning": "",
        "confirmation_level": "single",
        "notes": notes,
    }

    if not raw_sql.strip():
        result["notes"].append("输入为空，无可分析的 SQL")
        result["risk"] = "low"
        result["is_write"] = False
        result["operation"] = "OTHER"
        result["confirmation_level"] = "auto"
        return result

    # 1. Split — only first statement analyzed.
    first_sql, has_multiple = _split_first_statement(raw_sql)
    if has_multiple:
        result["notes"].append(
            "检测到多语句，仅分析第一条（其余语句被忽略）"
        )

    try:
        parsed_list = sqlparse.parse(first_sql)
        if not parsed_list:
            raise ValueError("sqlparse.parse 返回空列表")
        parsed = parsed_list[0]
    except Exception as exc:  # noqa: BLE001 — never crash the analyzer
        result["notes"].append(f"sqlparse 解析失败：{type(exc).__name__}: {exc}")
        result["operation"] = "OTHER"
        result["risk"] = "medium"
        result["is_write"] = True  # conservative
        return result

    operation = _classify_operation(parsed)
    result["operation"] = operation
    result["affected_tables"] = _extract_tables(parsed, operation)

    # WHERE clause detection (only meaningful for DML).
    if operation in {"UPDATE", "DELETE", "SELECT"}:
        result["has_where_clause"] = _has_where_clause(first_sql)

    # 2. Classify.
    is_destructive = False
    needs_explain = False

    if operation == "SELECT":
        result["risk"] = "low"
        result["is_write"] = False
        result["confirmation_level"] = "auto"
        result["rollback_hint"] = "n/a"
    elif operation == "INSERT":
        result["is_write"] = True
        if _has_insert_select(parsed):
            result["risk"] = "medium"
            needs_explain = True
            result["rollback_hint"] = "可通过 DELETE 还原插入的行（需保留主键）"
            result["confirmation_level"] = _confirm_level(tier, destructive=False)
        else:
            result["risk"] = "low"
            result["rollback_hint"] = "n/a"
            result["confirmation_level"] = _confirm_level(tier, destructive=False)
    elif operation == "UPDATE":
        result["is_write"] = True
        if result["has_where_clause"]:
            result["risk"] = "medium"
            needs_explain = True
            result["rollback_hint"] = "建议先执行 backup; 数据可通过 backup 恢复"
            result["confirmation_level"] = _confirm_level(tier, destructive=False)
        else:
            result["risk"] = "high"
            is_destructive = True
            result["needs_backup"] = True
            needs_explain = True
            result["rollback_hint"] = "建议先执行 backup; 数据可通过 backup 恢复"
            result["confirmation_level"] = _confirm_level(tier, destructive=True)
    elif operation == "DELETE":
        result["is_write"] = True
        if result["has_where_clause"]:
            result["risk"] = "medium"
            needs_explain = True
            result["rollback_hint"] = "建议先执行 backup; 数据可通过 backup 恢复"
            result["confirmation_level"] = _confirm_level(tier, destructive=False)
        else:
            result["risk"] = "high"
            is_destructive = True
            result["needs_backup"] = True
            needs_explain = True
            result["rollback_hint"] = "建议先执行 backup; 数据可通过 backup 恢复"
            result["confirmation_level"] = _confirm_level(tier, destructive=True)
    elif operation == "CREATE":
        result["risk"] = "low"
        result["is_write"] = True
        result["rollback_hint"] = "可通过 DROP 回滚 (但数据丢失)"
        result["confirmation_level"] = _confirm_level(tier, destructive=False)
    elif operation == "ALTER":
        if _has_drop_column(parsed):
            result["risk"] = "high"
            result["rollback_hint"] = "列数据将永久丢失，无法通过 down migration 恢复"
        else:
            result["risk"] = "medium"
            result["rollback_hint"] = "可通过反向 ALTER 回滚结构（数据可能丢失）"
        result["is_write"] = True
        result["confirmation_level"] = _confirm_level(tier, destructive=False)
    elif operation == "DROP":
        result["is_write"] = True
        op_upper = str(first_sql).upper()
        if "DATABASE" in op_upper or "SCHEMA" in op_upper or "TABLE" in op_upper:
            result["risk"] = "high"
            result["rollback_available"] = False
            result["needs_backup"] = True
            is_destructive = True
        else:
            # DROP INDEX / DROP CONSTRAINT — less catastrophic.
            result["risk"] = "medium"
            result["rollback_available"] = True
        result["rollback_hint"] = (
            "数据将永久丢失。建议先执行: uv run --directory "
            "~/.ccb-dev/skills/dbctl/scripts python snapshot.py take "
            f"--profile={profile_name}"
        )
        result["confirmation_level"] = _confirm_level(tier, destructive=is_destructive)
    elif operation == "TRUNCATE":
        result["risk"] = "high"
        result["is_write"] = True
        result["rollback_available"] = False
        result["needs_backup"] = True
        is_destructive = True
        result["rollback_hint"] = (
            "数据将永久丢失。建议先执行: uv run --directory "
            "~/.ccb-dev/skills/dbctl/scripts python snapshot.py take "
            f"--profile={profile_name}"
        )
        result["confirmation_level"] = _confirm_level(tier, destructive=True)
    elif operation in {"GRANT", "REVOKE"}:
        result["risk"] = "low"
        result["is_write"] = True
        result["rollback_hint"] = "可通过 REVOKE / GRANT 反向操作回滚"
        result["confirmation_level"] = _confirm_level(tier, destructive=False)
    elif operation == "MERGE":
        result["risk"] = "medium"
        result["is_write"] = True
        needs_explain = True
        result["rollback_hint"] = "建议先执行 backup; 数据可通过 backup 恢复"
        result["confirmation_level"] = _confirm_level(tier, destructive=False)
    else:
        # Conservative default.
        result["risk"] = "medium"
        result["is_write"] = True
        result["rollback_hint"] = "未知操作类型，请人工评估"
        result["confirmation_level"] = _confirm_level(tier, destructive=False)
        result["notes"].append(
            f"无法识别操作类型，按保守策略标为 medium / is_write=true"
        )

    # 3. EXPLAIN for row estimate.
    est_rows, method, est_notes = _estimate_rows(
        profile, first_sql, operation, needs_explain
    )
    result["estimated_rows"] = est_rows
    result["row_estimate_method"] = method
    result["notes"].extend(est_notes)

    # 5. tier_warning (only prod).
    result["tier_warning"] = _tier_warning(tier, is_destructive, profile_name)

    return result


def _confirm_level(tier: str, destructive: bool) -> str:
    """Map (tier, destructive) to a confirmation level label."""
    if tier == "prod":
        return "triple" if destructive else "double"
    # dev / sit / uat / ver
    return "single+backup" if destructive else "single"


def _tier_warning(tier: str, destructive: bool, profile_name: str) -> str:
    if tier != "prod":
        return ""
    base = (
        "⚠️ 生产环境（prod）双重确认：用户须输入 CONFIRM "
        f"{profile_name}"
    )
    if destructive:
        base += "；此操作不可逆，请确认有可用备份"
    return base


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------


def main() -> None:
    parser = argparse.ArgumentParser(
        prog="safety.py",
        description="dbctl 写操作风险评估：读 SQL from stdin，输出 JSON 风险分析",
    )
    sub = parser.add_subparsers(dest="command", required=True)
    analyze_p = sub.add_parser("analyze", help="分析 stdin 中的 SQL")
    analyze_p.add_argument(
        "--profile", required=True, help="目标 profile 名称（来自 profiles.yaml）"
    )

    args = parser.parse_args()
    profile = load_profile(args.profile)

    if args.command == "analyze":
        raw_sql = sys.stdin.read()
        result = analyze_sql(raw_sql, profile)
        print(json.dumps(result, indent=2, ensure_ascii=False))
        # Exit 0 always — errors are surfaced in the JSON notes field.
        sys.exit(0)


if __name__ == "__main__":
    main()
