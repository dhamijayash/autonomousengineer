"""Deploy: dbt build against Databricks and `databricks bundle deploy`."""
from __future__ import annotations

import shutil
import subprocess

from .config import Config
from .report import Report
from .validate import run_dbt


def deploy(cfg: Config, report: Report, target: str = "dev", dry_run: bool = True, run_job: bool = False) -> bool:
    out = cfg.output_dir
    steps = [("dbt", ["build", "--target", target]),
             ("bundle", ["databricks", "bundle", "validate", "-t", target]),
             ("bundle", ["databricks", "bundle", "deploy", "-t", target])]
    if run_job:
        steps.append(("bundle", ["databricks", "bundle", "run", "-t", target, f"{cfg.project_name}_daily_batch"]))
    for kind, cmd in steps:
        shown = ("dbt " + " ".join(cmd)) if kind == "dbt" else " ".join(cmd)
        if dry_run:
            print(f"[dry-run] (cd {out}{'/dbt' if kind == 'dbt' else ''} && {shown})")
            continue
        if kind == "dbt":
            res = run_dbt(cmd, out / "dbt")
        else:
            if not shutil.which("databricks"):
                report.add("deploy", "deploy", "error", "databricks CLI not installed")
                return False
            res = subprocess.run(cmd, cwd=out, capture_output=True, text=True)
        if res.returncode != 0:
            report.add("deploy", "deploy", "error", f"`{shown}` failed: {(res.stdout + res.stderr)[-800:]}")
            return False
        report.add("deploy", "deploy", "info", f"`{shown}` succeeded")
    return True
