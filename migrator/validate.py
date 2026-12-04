"""Validation: static checks on generated artefacts (with an LLM fix loop) and Redshift vs Databricks data checks."""
from __future__ import annotations

import json
import re
import shutil
import subprocess
from pathlib import Path

import sqlglot

from .config import Config
from .inventory import Inventory, Table
from .llm import LLMClient
from .report import Report

_DIRECTORY_HEADER = re.compile(r"INSERT\s+OVERWRITE\s+DIRECTORY\s+'[^']*'\s+USING\s+\w+(\s+OPTIONS\s*\([^)]*\))?", re.I)
_NUMERIC = re.compile(r"^(NUMERIC|DECIMAL|INT|INTEGER|BIGINT|SMALLINT|REAL|DOUBLE|FLOAT)", re.I)


def dbt_executable() -> str | None:
    venv = Path(__file__).resolve().parents[1] / ".venv" / "bin" / "dbt"
    return str(venv) if venv.exists() else shutil.which("dbt")


def run_dbt(args: list[str], project_dir: Path) -> subprocess.CompletedProcess:
    exe = dbt_executable()
    if not exe:
        raise RuntimeError("dbt not installed: pip install dbt-databricks")
    return subprocess.run([exe, *args, "--project-dir", str(project_dir), "--profiles-dir", str(project_dir)],
                          capture_output=True, text=True)


def _failing_file(output: str, project_dir: Path) -> Path | None:
    for m in re.finditer(r"((?:models|snapshots|macros|tests)/[\w/.-]+\.(?:sql|yml))", output):
        p = project_dir / m.group(1)
        if p.exists():
            return p
    return None


class Validator:
    def __init__(self, inv: Inventory, cfg: Config, report: Report, llm: LLMClient | None = None):
        self.inv, self.cfg, self.report = inv, cfg, report
        self.llm = llm or LLMClient(cfg.llm)
        self.dbt_dir = cfg.output_dir / "dbt"

    # ------------------------------------------------------------------ static
    def check_sql_files(self) -> int:
        bad = 0
        for p in sorted((self.cfg.output_dir / "sql").rglob("*.sql")):
            try:
                # sqlglot has no grammar for INSERT OVERWRITE DIRECTORY: validate the exported query only
                sqlglot.parse(_DIRECTORY_HEADER.sub("", p.read_text()), read="databricks")
            except sqlglot.errors.SqlglotError as e:
                bad += 1
                self.report.add(str(p.relative_to(self.cfg.output_dir)), "validate", "error",
                                f"Databricks SQL does not parse: {str(e).splitlines()[0]}")
        return bad

    def dbt_parse_loop(self, command: str = "parse") -> bool:
        """Run `dbt parse` (offline) or `dbt compile`; on failure ask the LLM to fix the failing file and retry."""
        attempts = self.cfg.llm.max_fix_attempts if self.llm.enabled else 0
        for attempt in range(attempts + 1):
            res = run_dbt([command, "--no-partial-parse"], self.dbt_dir)
            out = res.stdout + res.stderr
            if res.returncode == 0:
                self.report.stats.setdefault("validation", {})[f"dbt {command}"] = f"passed (attempt {attempt + 1})"
                return True
            path = _failing_file(out, self.dbt_dir)
            err = "\n".join(l for l in out.splitlines() if "Error" in l or "error" in l)[-2000:]
            if attempt >= attempts or not path:
                self.report.add(str(path.relative_to(self.dbt_dir)) if path else "dbt", "validate", "error",
                                f"dbt {command} failed: {err[-500:]}")
                self.report.stats.setdefault("validation", {})[f"dbt {command}"] = "failed"
                return False
            fixed = self.llm.fix_file(str(path.relative_to(self.dbt_dir)), path.read_text(), err)
            path.write_text(fixed)
            self.report.add(str(path.relative_to(self.dbt_dir)), "validate", "warning",
                            f"rewritten by LLM after dbt {command} failure (attempt {attempt + 1}); review the diff")
        return False

    # ------------------------------------------------------------------ data
    def profile_sql(self, t: Table, catalog: str | None = None) -> str:
        nums = [c.name for c in t.columns if _NUMERIC.match(c.type) and not c.identity][:10]
        name = f"{catalog}.{t.fqn}" if catalog else t.fqn
        aggs = ["COUNT(*) AS row_count"] + [f"CAST(SUM({c}) AS DECIMAL(38,4)) AS sum_{c}" for c in nums]
        return f"SELECT {', '.join(aggs)} FROM {name}"

    def write_data_checks(self) -> Path:
        checks = {t.fqn: {"redshift": self.profile_sql(t), "databricks": self.profile_sql(t, self.cfg.databricks.catalog)}
                  for t in self.inv.tables.values() if self.inv.layer_of(t.fqn, self.cfg.layers)}
        p = self.cfg.output_dir / "migration" / "data_checks.json"
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(json.dumps(checks, indent=2, sort_keys=True) + "\n")
        return p

    def compare_data(self, connections, tolerance: float = 0.0001) -> dict[str, str]:
        results = {}
        for t in self.inv.tables.values():
            if not self.inv.layer_of(t.fqn, self.cfg.layers):
                continue
            try:
                rs = connections.redshift_execute(self.profile_sql(t))[0]
                db = connections.databricks_execute(self.profile_sql(t, self.cfg.databricks.catalog))[0]
            except Exception as e:  # noqa: BLE001
                self.report.add(t.fqn, "validate", "error", f"data check failed to run: {e}")
                results[t.fqn] = "error"
                continue
            diffs = [i for i, (a, b) in enumerate(zip(rs, db))
                     if (a or 0) != (b or 0) and abs(float(a or 0) - float(b or 0)) > tolerance * max(1, abs(float(a or 0)))]
            results[t.fqn] = "match" if not diffs else "mismatch"
            if diffs:
                self.report.add(t.fqn, "validate", "error", f"row count / checksum mismatch: redshift={rs} databricks={db}")
        self.report.stats.setdefault("validation", {})["data checks"] = (
            f"{sum(v == 'match' for v in results.values())}/{len(results)} tables match")
        return results
