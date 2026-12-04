"""Consistency checks for the synthetic Redshift estate (redshift_estate/)."""
from __future__ import annotations

import filecmp
import json
import os
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import pytest
import sqlglot
import yaml
from sqlglot import exp

ROOT = Path(__file__).resolve().parents[1]
ESTATE = ROOT / "redshift_estate"
CATALOG = yaml.safe_load((ESTATE / "catalog" / "estate.yml").read_text())
SUBDOMAINS = CATALOG["subdomains"]
LAYERS = ("ingestion", "integration", "insights")
SCRIPTS = ESTATE / "orchestration" / "scripts"

sys.path.insert(0, str(ROOT / "tools"))
import generate_estate  # noqa: E402


def tables():
    for sub, sd in SUBDOMAINS.items():
        for layer in LAYERS:
            for spec in sd.get(layer, []):
                yield sub, layer, spec


def derived_tables():
    return [(s, l, t) for s, l, t in tables() if l != "ingestion"]


ALL_TABLES = {f"{l}_{s}.{t['name']}" for s, l, t in tables()}
CONTROL_TABLES = {f"{CATALOG['control']['schema']}.{t['name']}" for t in CATALOG["control"]["tables"]}


def view_file(sub, layer, spec) -> Path:
    return ESTATE / "views" / layer / sub / f"{spec['view']}.sql"


def referenced_tables(sql: str) -> set[str]:
    tree = sqlglot.parse_one(sql, read="redshift")
    ctes = {c.alias_or_name for c in tree.find_all(exp.CTE)}
    out = set()
    for t in tree.find_all(exp.Table):
        if t.db:
            out.add(f"{t.db}.{t.name}")
        elif t.name not in ctes:
            out.add(t.name)
    created = tree.this.sql() if isinstance(tree, exp.Create) else None
    out.discard(created)
    return out


def test_six_subdomains_three_layers():
    assert set(SUBDOMAINS) == {"customer", "policy", "claims", "finance", "corporate", "legal_risk"}
    for sub, sd in SUBDOMAINS.items():
        for layer in LAYERS:
            assert sd.get(layer), f"{sub} has no {layer} objects"


def test_generated_artefacts_are_up_to_date(tmp_path):
    copy = tmp_path / "redshift_estate"
    shutil.copytree(ESTATE, copy)
    generate_estate.Generator(copy).run()
    cmp = filecmp.dircmp(ESTATE, copy)

    def diffs(c, prefix=""):
        out = [prefix + f for f in c.diff_files + c.left_only + c.right_only]
        for name, sub in c.subdirs.items():
            out += diffs(sub, f"{prefix}{name}/")
        return out

    assert diffs(cmp) == [], "run `python tools/generate_estate.py` and commit the output"


@pytest.mark.parametrize("path", sorted((ESTATE / "views").rglob("*.sql")) + sorted((ESTATE / "ddl").rglob("*.sql")),
                         ids=lambda p: str(p.relative_to(ESTATE)))
def test_sql_parses_as_redshift(path):
    for stmt in sqlglot.parse(path.read_text(), read="redshift"):
        assert stmt is not None


@pytest.mark.parametrize("sub,layer,spec", derived_tables(), ids=lambda v: v["name"] if isinstance(v, dict) else v)
def test_view_exists_and_matches_catalog(sub, layer, spec):
    path = view_file(sub, layer, spec)
    assert path.exists(), path
    sql = path.read_text()
    assert re.search(rf"CREATE OR REPLACE VIEW {layer}_{sub}\.{spec['view']}\b", sql)
    refs = referenced_tables(sql)
    unknown = refs - ALL_TABLES - CONTROL_TABLES
    assert not unknown, f"view references objects not in catalog: {unknown}"
    undeclared = refs - set(spec["depends_on"]) - CONTROL_TABLES
    assert not undeclared, f"view reads {undeclared} but catalog depends_on omits them"
    unused = set(spec["depends_on"]) - refs
    assert not unused, f"catalog depends_on lists {unused} but view does not read them"


@pytest.mark.parametrize("sub,layer,spec", derived_tables(), ids=lambda v: v["name"] if isinstance(v, dict) else v)
def test_view_projects_table_columns(sub, layer, spec):
    tree = sqlglot.parse_one(view_file(sub, layer, spec).read_text(), read="redshift")
    select = tree.expression
    while not isinstance(select, exp.Select):
        select = select.this if not isinstance(select, exp.Union) else select.left
    projected = {e.alias_or_name for e in select.expressions}
    expected = {c.split()[0] for c in spec["columns"] if "IDENTITY" not in c.upper()}
    if spec["load"]["type"] == "procedure":
        expected -= {"effective_from", "effective_to", "is_current"}
    assert expected <= projected, f"missing columns: {sorted(expected - projected)}"


def test_procedures_referenced_by_catalog_exist():
    for sub, layer, spec in derived_tables():
        if spec["load"]["type"] != "procedure":
            continue
        path = ESTATE / "procedures" / layer / sub / f"{spec['load']['procedure']}.sql"
        assert path.exists(), path
        assert f"PROCEDURE {layer}_{sub}.{spec['load']['procedure']}(" in path.read_text()


def test_every_ingestion_table_has_copy_and_unloads_exist():
    for sub, layer, spec in tables():
        if layer == "ingestion":
            assert (ESTATE / "copy" / sub / f"copy_{spec['name']}.sql").exists()
        if spec.get("unload"):
            assert layer == "insights"
            assert (ESTATE / "unload" / sub / f"unload_{spec['name']}.sql").exists()


def load_jobs():
    return yaml.safe_load((ESTATE / "orchestration/dependencies/job_dependencies.yml").read_text())["jobs"]


def test_job_graph_is_acyclic_and_scripts_exist():
    jobs = load_jobs()
    for name, j in jobs.items():
        assert set(j["upstream"]) <= set(jobs), name
        if j["script"]:
            assert (ESTATE / j["script"]).exists(), j["script"]
    seen, stack = set(), set()

    def visit(n):
        assert n not in stack, f"cycle at {n}"
        if n in seen:
            return
        stack.add(n)
        for u in jobs[n]["upstream"]:
            visit(u)
        stack.discard(n)
        seen.add(n)

    for n in jobs:
        visit(n)


def test_controlm_json_events_are_produced():
    produced, waited, names = set(), set(), set()
    files = sorted((ESTATE / "orchestration/controlm/json").glob("*.json"))
    assert len(files) == len(SUBDOMAINS) + 1
    for f in files:
        (folder, body), = json.loads(f.read_text()).items()
        assert body["Type"] == "Folder"
        for k, v in body.items():
            if isinstance(v, dict) and v.get("Type") == "Job:Command":
                names.add(k)
                produced |= {e["Event"] for e in v["AddEvents"]["Events"]}
                waited |= {e["Event"] for e in v.get("WaitForEvents", {}).get("Events", [])}
    assert waited <= produced, waited - produced
    assert names == set(load_jobs())


def test_controlm_xml_matches_json():
    root = ET.parse(ESTATE / "orchestration/controlm/xml/INS_DWH.xml").getroot()
    jobs = {j.get("JOBNAME"): j for j in root.iter("JOB")}
    assert set(jobs) == set(load_jobs())
    outs = {o.get("NAME") for o in root.iter("OUTCOND")}
    ins = {i.get("NAME") for i in root.iter("INCOND")}
    assert ins <= outs


def test_cross_subdomain_dependencies():
    jobs = load_jobs()
    edges = {(jobs[u]["subdomain"], j["subdomain"]) for j in jobs.values() for u in j["upstream"]}
    for a, b in [("policy", "claims"), ("claims", "finance"), ("claims", "legal_risk"), ("corporate", "legal_risk")]:
        assert (a, b) in edges, f"expected {a} -> {b}"


@pytest.mark.parametrize("script", sorted(SCRIPTS.glob("*.sh")), ids=lambda p: p.name)
def test_shell_syntax(script):
    subprocess.run(["bash", "-n", str(script)], check=True)


def test_run_redshift_sql_dry_run():
    env = dict(os.environ, DRY_RUN="1", DRY_RUN_SCALAR="42", SQL_HOME=str(ESTATE), REDSHIFT_IAM_ROLE="arn:aws:iam::123:role/x")
    out = subprocess.run(
        [str(SCRIPTS / "run_redshift_sql.sh"), "-j", "POL_ING_COPY_RAW_POLICY",
         "-f", "copy/policy/copy_raw_policy.sql", "-d", "20261203", "-o", "ingestion_policy.raw_policy"],
        env=env, check=True, capture_output=True, text=True).stdout
    assert "load_date=2026-12-03/" in out or "2026-12-03" in out
    assert "arn:aws:iam::123:role/x" in out
    assert "${" not in out
