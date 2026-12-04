"""`migrate` CLI: discover | translate | load | validate | deploy | run-all."""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import click

from .config import Config
from .connections import Connections
from .data_migration import DataMigration
from .databricks_sql import DatabricksSqlGenerator
from .dbt_project import DbtGenerator
from .deploy import deploy as do_deploy
from .inventory import Inventory
from .llm import LLMClient
from .orchestration import BundleGenerator
from .report import Report
from .validate import Validator


def migration_layout(dbt: DbtGenerator) -> tuple[dict[str, str], dict[str, list[str]]]:
    """Snapshot names and partition columns the historical load must match so dbt can continue the tables."""
    snaps = {fqn: m["snapshot"] for fqn, m in dbt.models.items() if m.get("snapshot")}
    parts = {fqn: m["unique_key"] for fqn, m in dbt.models.items() if m["strategy"] == "insert_overwrite"}
    return snaps, parts


class Ctx:
    def __init__(self, config_path: str):
        self.cfg = Config.load(config_path)
        self.report = Report()
        self.inv: Inventory | None = None

    def inventory(self) -> Inventory:
        if self.inv is None:
            self.inv = Inventory.from_dir(self.cfg.source_dir)
            for issue in self.inv.issues:
                self.report.add("discovery", "discover", "warning", issue)
        return self.inv

    def finish(self, stem: str = "migration_report") -> None:
        path = self.report.write(self.cfg.output_dir / "reports", self.inventory().summary(), stem)
        c = self.report.counts()
        click.echo(f"report: {path}  (" + ", ".join(f"{k}={v}" for k, v in sorted(c.items())) + ")")


pass_ctx = click.make_pass_decorator(Ctx)


@click.group()
@click.option("--config", "-c", default="migrator.yml", show_default=True, help="Path to migrator.yml")
@click.pass_context
def main(ctx, config):
    """Autonomous Redshift -> Databricks (dbt) migration engineer."""
    ctx.obj = Ctx(config)


def _discover(c: Ctx) -> Inventory:
    inv = c.inventory()
    out = c.cfg.output_dir / "reports"
    out.mkdir(parents=True, exist_ok=True)
    (out / "inventory.json").write_text(inv.to_json() + "\n")
    click.echo("discovered " + ", ".join(f"{k}={v}" for k, v in inv.summary().items()))
    return inv


def _translate(c: Ctx) -> DbtGenerator:
    inv = c.inventory()
    for sub in ("dbt", "sql", "resources", "migration/redshift_unload", "migration/databricks_load", "migration/post_load"):
        shutil.rmtree(c.cfg.output_dir / sub, ignore_errors=True)
    dbt = DbtGenerator(inv, c.cfg, c.report)
    dbt.generate()
    sql_files = DatabricksSqlGenerator(inv, c.cfg, c.report).generate()
    BundleGenerator(inv, c.cfg, c.report, dbt.models, sql_files).generate()
    DataMigration(inv, c.cfg, c.report, *migration_layout(dbt)).generate()
    Validator(inv, c.cfg, c.report).write_data_checks()
    click.echo(f"generated Databricks project in {c.cfg.output_dir}")
    return dbt


@main.command()
@pass_ctx
def discover(c: Ctx):
    """Inventory the Redshift codebase (DDL, views, procedures, COPY/UNLOAD, Control-M)."""
    _discover(c)
    c.finish("discover_report")


@main.command()
@pass_ctx
def translate(c: Ctx):
    """Generate the dbt project, Databricks SQL, Asset Bundle and data-migration scripts."""
    _discover(c)
    _translate(c)
    c.finish()


@main.command()
@click.option("--execute", is_flag=True, help="Run against Redshift/Databricks (default: dry run)")
@click.option("--parallelism", default=4, show_default=True)
@click.option("--table", "tables", multiple=True, help="Limit to schema.table (repeatable)")
@pass_ctx
def load(c: Ctx, execute, parallelism, tables):
    """Historical data migration: UNLOAD -> S3 -> COPY INTO (resumable)."""
    inv = c.inventory()
    dbt = DbtGenerator(inv, c.cfg, Report())
    dbt.root = c.cfg.output_dir / ".scratch_dbt"
    dbt.generate()
    shutil.rmtree(dbt.root, ignore_errors=True)
    if execute and not (c.cfg.redshift.configured and c.cfg.databricks.configured):
        raise click.UsageError("redshift and databricks connection settings are required for --execute")
    state = DataMigration(inv, c.cfg, c.report, *migration_layout(dbt)).run(Connections(c.cfg), dry_run=not execute,
                                                            parallelism=parallelism, only=list(tables) or None)
    click.echo(json.dumps({s: sum(v == s for v in state.values()) for s in set(state.values())}))
    c.finish("load_report")


@main.command()
@click.option("--data", is_flag=True, help="Also compare row counts/checksums (needs connections)")
@click.option("--compile", "compile_", is_flag=True, help="Run dbt compile (needs Databricks) instead of dbt parse")
@pass_ctx
def validate(c: Ctx, data, compile_):
    """Static checks (SQL parse, dbt parse/compile with LLM fix loop) and optional data reconciliation."""
    v = Validator(c.inventory(), c.cfg, c.report)
    v.check_sql_files()
    ok = v.dbt_parse_loop("compile" if compile_ else "parse")
    if data:
        v.compare_data(Connections(c.cfg))
    c.finish("validate_report")
    sys.exit(0 if ok and not [f for f in c.report.findings if f.level == "error"] else 1)


@main.command()
@click.option("--target", default="dev", show_default=True)
@click.option("--execute", is_flag=True, help="Actually run dbt build and bundle deploy (default: dry run)")
@click.option("--run-job", is_flag=True, help="Trigger the migrated daily job after deploying")
@pass_ctx
def deploy(c: Ctx, target, execute, run_job):
    """dbt build + databricks bundle deploy."""
    ok = do_deploy(c.cfg, c.report, target, dry_run=not execute, run_job=run_job)
    c.finish("deploy_report")
    sys.exit(0 if ok else 1)


@main.command("run-all")
@click.option("--execute", is_flag=True, help="Run load/validate-data/deploy against live systems")
@click.option("--target", default="dev", show_default=True)
@pass_ctx
def run_all(c: Ctx, execute, target):
    """discover -> translate -> validate (fix loop) -> [load -> data checks -> deploy]."""
    _discover(c)
    dbt = _translate(c)
    v = Validator(c.inventory(), c.cfg, c.report, LLMClient(c.cfg.llm))
    v.check_sql_files()
    ok = v.dbt_parse_loop("parse")
    if execute and ok:
        conns = Connections(c.cfg)
        DataMigration(c.inventory(), c.cfg, c.report, *migration_layout(dbt)).run(conns, dry_run=False)
        v.compare_data(conns)
        ok = do_deploy(c.cfg, c.report, target, dry_run=False)
    c.finish()
    blocking = c.report.blocking()
    click.echo(f"{len(blocking)} finding(s) need review" if blocking else "no blocking findings")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
