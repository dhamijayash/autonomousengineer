"""One-off historical data migration: Redshift UNLOAD (Parquet) -> S3 -> Databricks COPY INTO Delta."""
from __future__ import annotations

import json
import re
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from .config import Config
from .databricks_sql import delta_ddl
from .inventory import Inventory, Table
from .report import Report
from .sql_translate import map_type


class DataMigration:
    def __init__(self, inv: Inventory, cfg: Config, report: Report, snapshots: dict[str, str] | None = None,
                 partitions: dict[str, list[str]] | None = None):
        self.inv, self.cfg, self.report = inv, cfg, report
        self.catalog = cfg.databricks.catalog
        self.root = cfg.output_dir / "migration"
        self.snapshots = snapshots or {}          # table fqn -> snapshot name (SCD2 history seeding)
        self.partitions = partitions or {}        # table fqn -> partition columns (insert_overwrite models)
        self.state_file = self.root / "state.json"

    def tables(self) -> list[Table]:
        return [t for t in sorted(self.inv.tables.values(), key=lambda t: t.fqn)
                if self.inv.layer_of(t.fqn, self.cfg.layers)]

    def s3_path(self, t: Table) -> str:
        return f"{self.cfg.s3.migration_bucket.rstrip('/')}/{t.schema}/{t.name}/"

    def schema_sql(self) -> list[str]:
        return [f"CREATE SCHEMA IF NOT EXISTS {self.catalog}.{s}" for s in sorted({t.schema for t in self.tables()})]

    def unload_sql(self, t: Table) -> str:
        cols = [f"JSON_SERIALIZE({c.name}) AS {c.name}" if c.type.upper() == "SUPER" else c.name for c in t.columns]
        q = f"SELECT {', '.join(cols)} FROM {t.fqn}".replace("'", "''")
        return (f"UNLOAD ('{q}')\nTO '{self.s3_path(t)}'\nIAM_ROLE '{self.cfg.redshift.iam_role}'\n"
                "FORMAT AS PARQUET\nALLOWOVERWRITE\nMAXFILESIZE 512 MB;\n")

    def load_sql(self, t: Table) -> str:
        sel = ",\n    ".join(f"CAST({c.name} AS {'BIGINT' if c.identity else map_type(c.type, self.cfg.super_as_variant)})"
                             f" AS {c.name}" for c in t.columns)
        return (delta_ddl(t, self.catalog, self.cfg.super_as_variant, replace=True,
                          partition_by=self.partitions.get(t.fqn)) +
                f"\nCOPY INTO {self.catalog}.{t.fqn}\nFROM (\n  SELECT\n    {sel}\n  FROM '{self.s3_path(t)}'\n)\n"
                "FILEFORMAT = PARQUET\nCOPY_OPTIONS ('force' = 'true');\n")

    def seed_snapshot_sql(self, t: Table, snap: str) -> str:
        cols = [c.name for c in t.columns]
        key = next((c.name for c in t.columns if not c.identity), cols[0])
        frm = next(c for c in cols if re.search(r"(effective|valid)_from$|_start(_ts|_date)?$", c))
        to = next(c for c in cols if re.search(r"(effective|valid)_to$|_end(_ts|_date)?$", c))
        cur = next(c for c in cols if re.search(r"^is_current$|_current$", c))
        keep = [c for c in cols if c not in {frm, to, cur} and not any(x.identity and x.name == c for x in t.columns)
                and c not in ("_batch_id", "_load_ts")]
        return (f"-- Seeds dbt snapshot {snap} with Redshift SCD2 history so `dbt snapshot` continues it.\n"
                f"CREATE OR REPLACE TABLE {self.catalog}.{t.schema}.{snap} AS\nSELECT\n    " +
                ",\n    ".join(keep) +
                f",\n    MD5(CONCAT_WS('|', {key}, CAST({frm} AS STRING))) AS dbt_scd_id,\n"
                f"    {frm} AS dbt_updated_at,\n    {frm} AS dbt_valid_from,\n"
                f"    CASE WHEN {cur} THEN NULL ELSE {to} END AS dbt_valid_to\n"
                f"FROM {self.catalog}.{t.fqn};\n")

    def generate(self) -> None:
        for t in self.tables():
            for kind, sql in (("redshift_unload", self.unload_sql(t)), ("databricks_load", self.load_sql(t))):
                p = self.root / kind / t.schema / f"{t.name}.sql"
                p.parent.mkdir(parents=True, exist_ok=True)
                p.write_text(sql)
            if t.fqn in self.snapshots:
                p = self.root / "post_load" / f"seed_{self.snapshots[t.fqn]}.sql"
                p.parent.mkdir(parents=True, exist_ok=True)
                p.write_text(self.seed_snapshot_sql(t, self.snapshots[t.fqn]))
        self.report.stats["data migration"] = {"tables": len(self.tables()), "snapshot seeds": len(self.snapshots)}

    # ------------------------------------------------------------------ execution
    def run(self, connections, dry_run: bool = True, parallelism: int = 4, only: list[str] | None = None) -> dict:
        state = json.loads(self.state_file.read_text()) if self.state_file.exists() else {}
        todo = [t for t in self.tables() if state.get(t.fqn) != "loaded" and (not only or t.fqn in only)]
        for stmt in self.schema_sql():
            if dry_run:
                print(f"-- [dry-run]\n{stmt};")
            else:
                connections.databricks_execute(stmt)

        def migrate(t: Table) -> tuple[str, str]:
            try:
                if dry_run:
                    print(f"-- [dry-run] {t.fqn}\n{self.unload_sql(t)}{self.load_sql(t)}")
                    return t.fqn, "planned"
                started = time.time()
                connections.redshift_execute(self.unload_sql(t))
                for stmt in [s for s in self.load_sql(t).split(";\n") if s.strip()]:
                    connections.databricks_execute(stmt)
                self.report.add(t.fqn, "load", "info", f"migrated in {time.time() - started:.0f}s")
                return t.fqn, "loaded"
            except Exception as e:  # noqa: BLE001 - recorded and retried on next run
                self.report.add(t.fqn, "load", "error", f"migration failed: {e}")
                return t.fqn, "failed"

        with ThreadPoolExecutor(max_workers=parallelism) as pool:
            for fqn, status in pool.map(migrate, todo):
                state[fqn] = status
        if not dry_run:
            for fqn, snap in self.snapshots.items():
                if state.get(fqn) == "loaded":
                    t = self.inv.tables[fqn]
                    connections.databricks_execute(self.seed_snapshot_sql(t, snap))
            self.state_file.parent.mkdir(parents=True, exist_ok=True)
            self.state_file.write_text(json.dumps(state, indent=2, sort_keys=True) + "\n")
        return state
