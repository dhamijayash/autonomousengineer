"""Tests for the Redshift -> Databricks migrator, run offline against the synthetic estate."""
from __future__ import annotations

import filecmp
import json
import re
import shutil
from pathlib import Path

import pytest
import sqlglot
import yaml
from click.testing import CliRunner

from migrator.cli import main
from migrator.config import Config
from migrator.inventory import Inventory
from migrator.orchestration import quartz_cron
from migrator.procedures import classify
from migrator.sql_translate import Templater, expression_to_databricks, map_type, to_databricks
from migrator.validate import dbt_executable

ROOT = Path(__file__).resolve().parents[1]
ESTATE = ROOT / "redshift_estate"


@pytest.fixture(scope="session")
def inv() -> Inventory:
    return Inventory.from_dir(ESTATE)


@pytest.fixture(scope="session")
def project(tmp_path_factory) -> Path:
    out = tmp_path_factory.mktemp("out")
    cfg = yaml.safe_load((ROOT / "migrator.yml").read_text())
    cfg.update(source_dir=str(ESTATE), output_dir=str(out / "databricks_project"))
    (out / "migrator.yml").write_text(yaml.safe_dump(cfg))
    res = CliRunner().invoke(main, ["-c", str(out / "migrator.yml"), "translate"])
    assert res.exit_code == 0, res.output
    return out / "databricks_project"


# ---------------------------------------------------------------- discovery
def test_inventory_counts(inv):
    assert inv.summary() == {"tables": 57, "views": 31, "procedures": 15, "functions": 2,
                             "copies": 23, "unloads": 7, "loads": 31, "jobs": 69}
    assert inv.issues == []


def test_inventory_physical_design_and_lineage(inv):
    t = inv.tables["integration_customer.dim_customer"]
    assert (t.diststyle, t.distkey, t.sortkey) == ("KEY", "party_id", ["party_id", "effective_from"])
    assert inv.procedures["integration_claims.sp_merge_claim"].writes == ["integration_claims.claim"]
    assert "integration_claims.v_claim" in inv.procedures["integration_claims.sp_merge_claim"].reads
    assert set(inv.jobs["CLM_INT_LOAD_CLAIM"].upstream) >= {"CLM_ING_COPY_RAW_CLAIM_HEADER"}


def test_every_derived_table_has_view_and_load(inv):
    derived = [t for t in inv.tables if inv.layer_of(t, ["ingestion", "integration", "insights"]) in
               ("integration", "insights")]
    assert len(derived) == 31
    for t in derived:
        assert inv.view_for(t), t
        assert t in inv.loads, t


# ---------------------------------------------------------------- translation
@pytest.mark.parametrize("redshift,expected", [
    ("SELECT NVL(a, 0) FROM t", "COALESCE(a, 0)"),
    ("SELECT GETDATE()", "CURRENT_TIMESTAMP()"),
    ("SELECT x::DATE FROM t", "CAST(x AS DATE)"),
    ("SELECT DECODE(s, 'A', 1, 'B', 2, 0) FROM t", "CASE WHEN s = 'A' THEN 1 WHEN s = 'B' THEN 2 ELSE 0 END"),
    ("SELECT TRUNC(GETDATE())", "CAST(CURRENT_TIMESTAMP() AS DATE)"),
    ("SELECT CAST(a AS INT) / 3 FROM t", "CAST(a AS INT) DIV 3"),
    ("SELECT CAST(a AS VARCHAR(20)) FROM t", "CAST(a AS STRING)"),
])
def test_redshift_idioms(redshift, expected):
    tr = to_databricks(redshift, pretty=False)
    assert tr.ok, tr.errors
    assert expected in tr.sql


def test_untranslatable_sql_is_flagged():
    tr = to_databricks("SELECT FROM WHERE (")
    assert not tr.ok


def test_templater_rewrites_relations_and_udfs():
    tmpl = Templater(lambda f: "{{ ref('%s') }}" % f.split(".")[1] if f.startswith("integration") else None,
                     {"etl_control.f_fiscal_quarter": "f_fiscal_quarter"})
    tr = to_databricks("SELECT etl_control.f_fiscal_quarter(c.period) AS q FROM integration_claims.claim c "
                       "JOIN other.t o ON o.id = c.id", tmpl)
    assert "{{ ref('claim') }} AS c" in tr.sql
    assert "{{ f_fiscal_quarter('c.period') }}" in tr.sql
    assert "other.t" in tr.sql


def test_super_navigation_becomes_json_path():
    tr = to_databricks("SELECT f.details.detection.channel::VARCHAR(30) AS c FROM t f",
                       Templater(lambda _: None, {}, {"details"}), pretty=False)
    assert "CAST(f.details:detection.channel AS STRING)" in tr.sql


def test_business_date_placeholder():
    assert expression_to_databricks("d = __business_date__") == "d = {{ business_date() }}"


@pytest.mark.parametrize("rs,dbx", [("VARCHAR(30)", "STRING"), ("NUMERIC(18,2)", "DECIMAL(18,2)"),
                                    ("BIGINT", "BIGINT"), ("SUPER", "STRING"), ("TIMESTAMPTZ", "TIMESTAMP"),
                                    ("DOUBLE PRECISION", "DOUBLE"), ("BOOLEAN", "BOOLEAN")])
def test_type_mapping(rs, dbx):
    assert map_type(rs) == dbx
    assert map_type("SUPER", super_as_variant=True) == "VARIANT"


def test_all_views_translate(inv):
    for v in inv.views.values():
        tr = to_databricks(v.sql)
        assert tr.ok, (v.fqn, tr.errors)
        sqlglot.parse_one(tr.sql, read="databricks")


# ---------------------------------------------------------------- procedures
@pytest.mark.parametrize("target,pattern,key", [
    ("integration_customer.dim_customer", "scd2", ["party_id"]),
    ("integration_policy.dim_policy", "scd2", ["policy_no"]),
    ("integration_claims.claim", "merge", ["claim_no"]),
    ("integration_policy.premium_transaction", "merge", ["txn_id"]),
    ("integration_legal_risk.fraud_alert", "merge", ["alert_id"]),
    ("integration_finance.gl_journal_line", "window_reload", []),
    ("insights_claims.claims_kpi_daily", "window_reload", []),
    ("insights_finance.loss_ratio_monthly", "full_refresh", []),
])
def test_procedure_classification(inv, target, pattern, key):
    plan = classify(inv.procedures[inv.loads[target].procedure], target, inv)
    assert plan.pattern == pattern
    assert plan.unique_key == key


def test_watermark_detected(inv):
    t = "integration_policy.premium_transaction"
    assert classify(inv.procedures[inv.loads[t].procedure], t, inv).watermark_column == "source_updated_ts"


# ---------------------------------------------------------------- generated project
def test_one_model_per_derived_table(project, inv):
    models = sorted(p.stem for p in (project / "dbt/models").rglob("*.sql"))
    assert len(models) == 31
    assert sorted(p.stem for p in (project / "dbt/snapshots").rglob("*.sql")) == ["snap_dim_customer", "snap_dim_policy"]


def test_models_use_ref_and_source_only(project, inv):
    schemas = {t.split(".")[0] for t in inv.tables}
    for p in (project / "dbt").rglob("*.sql"):
        text = p.read_text()
        assert "TODO(migrator)" not in text, p
        for s in schemas:
            body = re.sub(r"^--.*$|\{#.*?#\}", "", text, flags=re.M | re.S)
            assert not re.search(rf"\b{s}\.\w+", body), (p, s)


def test_no_redshift_only_syntax_in_output(project):
    bad = re.compile(r"\b(GETDATE|NVL|NVL2|DECODE|DISTKEY|SORTKEY|DISTSTYLE|ENCODE|LISTAGG)\b|::", re.I)
    for p in list((project / "dbt").rglob("*.sql")) + list((project / "sql").rglob("*.sql")):
        body = re.sub(r"^--.*$|\{#.*?#\}", "", p.read_text(), flags=re.M | re.S)
        assert not bad.search(body), (p, bad.search(body).group(0))


def test_incremental_configs(project):
    claim = (project / "dbt/models/integration/claims/claim.sql").read_text()
    assert "incremental_strategy='merge'" in claim and "unique_key='claim_no'" in claim
    kpi = (project / "dbt/models/insights/claims/claims_kpi_daily.sql").read_text()
    assert "replace_where" in kpi and "business_date()" in kpi
    dim = (project / "dbt/models/integration/customer/dim_customer.sql").read_text()
    assert "ref('snap_dim_customer')" in dim and "dbt_valid_from AS effective_from" in dim


def test_udf_macros_use_integer_division(project):
    q = (project / "dbt/macros/udfs/f_fiscal_quarter.sql").read_text()
    assert "DIV 3" in q and "{{ arg1 }}" in q


def test_ingestion_and_exports(project):
    copies = list((project / "sql/ingestion").rglob("*.sql"))
    exports = list((project / "sql/exports").rglob("*.sql"))
    assert len(copies) == 23 and len(exports) == 7
    for p in copies:
        assert len(re.findall(r"^COPY INTO ", p.read_text(), re.M)) == 1
    assert "FILEFORMAT = PARQUET" in "".join(p.read_text() for p in copies)


def test_bundle_matches_controlm(project, inv):
    bundle = yaml.safe_load((project / "databricks.yml").read_text())
    assert bundle["include"] == ["resources/*.yml"]
    job = next(iter(yaml.safe_load(next((project / "resources").glob("*.yml")).read_text())["resources"]["jobs"].values()))
    keys = {t["task_key"] for t in job["tasks"]}
    assert len(keys) == len(job["tasks"]) == 23 + 31 + 7
    for t in job["tasks"]:
        for d in t.get("depends_on", []):
            assert d["task_key"] in keys
        for f in [t.get("sql_task", {}).get("file", {}).get("path")]:
            if f:
                assert (project / "resources" / f).resolve().exists(), f
    assert job["schedule"]["quartz_cron_expression"] == "0 30 1 ? * *"


def test_load_creates_schemas_before_tables(inv):
    class Recorder:
        def __init__(self):
            self.sql = []

        def redshift_execute(self, sql):
            self.sql.append(sql)

        def databricks_execute(self, sql):
            self.sql.append(sql)

    from migrator.data_migration import DataMigration
    from migrator.report import Report
    cfg = Config(source_dir=ESTATE, output_dir=Path("/nonexistent"))
    rec = Recorder()
    mig = DataMigration(inv, cfg, Report())
    mig.state_file = Path(pytest.importorskip("tempfile").mkdtemp()) / "state.json"
    state = mig.run(rec, dry_run=False, parallelism=1, only=["integration_claims.claim"])
    assert state["integration_claims.claim"] == "loaded"
    first_table = next(i for i, q in enumerate(rec.sql) if "CREATE OR REPLACE TABLE" in q)
    assert any("CREATE SCHEMA IF NOT EXISTS" in q and "integration_claims" in q for q in rec.sql[:first_table])


def test_quartz_cron():
    assert quartz_cron(["MON", "FRI"], "2215") == "0 15 22 ? * MON,FRI"


def test_data_migration_scripts(project):
    unloads = list((project / "migration/redshift_unload").rglob("*.sql"))
    loads = list((project / "migration/databricks_load").rglob("*.sql"))
    assert len(unloads) == len(loads) == 54
    seed = (project / "migration/post_load/seed_snap_dim_customer.sql").read_text()
    assert "CASE WHEN is_current THEN NULL ELSE effective_to END AS dbt_valid_to" in seed
    kpi = (project / "migration/databricks_load/insights_claims/claims_kpi_daily.sql").read_text()
    model = (project / "dbt/models/insights/claims/claims_kpi_daily.sql").read_text()
    if "insert_overwrite" in model:
        assert "PARTITIONED BY" in kpi and "CLUSTER BY" not in kpi
    overwrite = [p for p in (project / "dbt/models").rglob("*.sql") if "insert_overwrite" in p.read_text()]
    assert overwrite
    for m in overwrite:
        ddl = next((project / "migration/databricks_load").rglob(f"{m.stem}.sql")).read_text()
        assert "PARTITIONED BY" in ddl and "CLUSTER BY" not in ddl, m
    checks = json.loads((project / "migration/data_checks.json").read_text())
    assert "COUNT(*)" in checks["integration_claims.claim"]["databricks"]


def test_report(project):
    report = json.loads((project / "reports/migration_report.json").read_text())
    assert report["inventory"]["tables"] == 57
    assert not [f for f in report["findings"] if f["level"] == "error"]


@pytest.mark.skipif(not dbt_executable(), reason="dbt-databricks not installed")
def test_dbt_parse(project):
    res = CliRunner().invoke(main, ["-c", str(project.parent / "migrator.yml"), "validate"])
    assert res.exit_code == 0, res.output


def test_committed_project_is_current(project):
    """databricks_project/ in the repo must be regenerated after changing the migrator or the estate."""
    committed = ROOT / "databricks_project"
    ignore = {"target", "reports", "logs", ".user.yml"}
    diffs = []

    def walk(a: Path, b: Path):
        cmp = filecmp.dircmp(a, b, ignore=list(ignore))
        diffs.extend(cmp.left_only + cmp.right_only)
        diffs.extend(str(a / f) for f in cmp.diff_files)
        for sub in cmp.common_dirs:
            walk(a / sub, b / sub)

    walk(committed, project)
    assert not diffs, f"run `migrate translate` and commit: {diffs[:5]}"


def test_dry_run_commands(project):
    cfg = str(project.parent / "migrator.yml")
    res = CliRunner().invoke(main, ["-c", cfg, "load"])
    assert res.exit_code == 0 and '"planned": 54' in res.output
    assert res.output.index("CREATE SCHEMA IF NOT EXISTS") < res.output.index("CREATE OR REPLACE TABLE")
    res = CliRunner().invoke(main, ["-c", cfg, "deploy"])
    assert res.exit_code == 0 and "bundle deploy" in res.output
    res = CliRunner().invoke(main, ["-c", cfg, "load", "--execute"])
    assert res.exit_code != 0
