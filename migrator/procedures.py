"""Classifies Redshift stored procedures into dbt materialisation patterns."""
from __future__ import annotations

import re
from dataclasses import dataclass, field

from .inventory import Inventory, Procedure

_DECLARE = re.compile(r"^[ \t]*(\w+)[ \t]+[\w(), \t]+?[ \t]*:=[ \t]*(.+?);[ \t]*(?:--.*)?$", re.M)


@dataclass
class ProcPlan:
    procedure: str
    target: str
    pattern: str                    # scd2 | merge | window_reload | full_refresh | unknown
    source_view: str | None = None
    unique_key: list[str] = field(default_factory=list)
    replace_predicate: str | None = None     # Redshift SQL (business date as __business_date__)
    source_filter: str | None = None         # Redshift SQL filter applied to the view on incremental runs
    watermark_column: str | None = None
    check_cols: list[str] = field(default_factory=list)
    notes: list[str] = field(default_factory=list)


def _substitute(expr: str, decls: dict[str, str]) -> str:
    for _ in range(5):
        new = expr
        for var, val in decls.items():
            new = re.sub(rf"\b{var}\b", f"({val})", new)
        new = re.sub(r"\bp_business_date\b", "__business_date__", new)
        if new == expr:
            break
        expr = new
    return expr


def _strip_alias(cond: str, alias: str) -> str:
    return re.sub(rf"\b{alias}\.", "", cond)


def classify(proc: Procedure, target: str, inv: Inventory) -> ProcPlan:
    body = re.sub(r"--[^\n]*", "", proc.body)
    tname = target.split(".")[1]
    view = next((r for r in proc.reads if r in inv.views), None)
    plan = ProcPlan(proc.fqn, target, "unknown", source_view=view)
    decls = {m.group(1): m.group(2).strip() for m in _DECLARE.finditer(proc.body)}

    if re.search(r"RAISE\s+EXCEPTION", body, re.I):
        plan.notes.append("contains RAISE EXCEPTION data checks: re-implement as dbt tests")
    if re.search(rf"DELETE\s+FROM\s+{re.escape(target)}\s+WHERE[^;]*<\s*DATEADD", body, re.I):
        plan.notes.append("contains a retention purge: schedule as a Delta maintenance job (not a model concern)")

    upd = re.search(rf"UPDATE\s+{re.escape(target)}\s+SET\s+(.*?)\s+FROM\s+\w+\s+(\w+)\s+WHERE\s+{tname}\.(\w+)\s*=\s*\2\.\3"
                    rf"(.*?);", body, re.I | re.S)
    if upd and re.search(r"is_current\s*=\s*FALSE", upd.group(1), re.I):
        plan.pattern = "scd2"
        plan.unique_key = [upd.group(3)]
        hashes = re.findall(rf"{tname}\.(\w+)\s*<>\s*\w+\.\1", upd.group(4))
        plan.check_cols = hashes or ["all"]
        return plan

    merge = re.search(rf"MERGE\s+INTO\s+{re.escape(target)}\s+USING\s+([\w.]+)\s+(\w+)\s+ON\s+(.*?)\s+WHEN", body, re.I | re.S)
    if merge:
        plan.pattern = "merge"
        plan.unique_key = re.findall(rf"{tname}\.(\w+)\s*=\s*{merge.group(2)}\.\1", merge.group(3))
        if "load_watermark" in body:
            wm = re.search(r"WHERE\s+(\w+)\s*>\s*v_watermark", body, re.I)
            if wm:
                plan.watermark_column = wm.group(1)
        return plan

    del_using = re.search(rf"DELETE\s+FROM\s+{re.escape(target)}\s+USING\s+\w+\s+(\w+)\s+WHERE\s+{tname}\.(\w+)\s*=\s*\1\.\2",
                          body, re.I)
    if del_using:
        plan.pattern = "merge"
        plan.unique_key = [del_using.group(2)]
        plan.notes.append("delete/insert upsert mapped to MERGE on unique key; staging filter dropped (full compare)")
        return plan

    if re.search(rf"TRUNCATE\s+TABLE\s+{re.escape(target)}\b", body, re.I):
        plan.pattern = "full_refresh"
        return plan

    dele = re.search(rf"DELETE\s+FROM\s+{re.escape(target)}\s+WHERE\s+(.*?);", body, re.I | re.S)
    if dele:
        plan.pattern = "window_reload"
        plan.replace_predicate = _substitute(" ".join(dele.group(1).split()), decls)
        ins = re.search(rf"INSERT\s+INTO\s+{re.escape(target)}[^;]*?FROM\s+[\w.]+\s+WHERE\s+([^;]*);", body, re.I)
        if ins:
            plan.source_filter = _substitute(" ".join(ins.group(1).split()), decls)
        return plan

    plan.notes.append("procedure pattern not recognised: needs LLM or manual translation")
    return plan
