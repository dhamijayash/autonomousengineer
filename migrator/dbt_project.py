"""Generates a dbt-databricks project from the Redshift inventory."""
from __future__ import annotations

import re
from pathlib import Path

import sqlglot
import yaml
from sqlglot import exp

from .config import Config
from .inventory import Inventory, Table
from .procedures import ProcPlan, classify
from .report import Report
from .sql_translate import Templater, expression_to_databricks, map_type, scalar_to_databricks, to_databricks

AUDIT_COLUMNS = {"_batch_id", "_load_ts", "_business_date"}
BATCH_ID_SQL = "CAST(DATE_FORMAT({{ business_date() }}, 'yyyyMMdd') AS BIGINT)"

MACROS = {
    "business_date.sql": """{# Business date of the run (Control-M ODATE equivalent). Override with --vars '{business_date: 2026-12-03}'. #}
{% macro business_date() -%}
CAST('{{ var("business_date", run_started_at.strftime("%Y-%m-%d")) }}' AS DATE)
{%- endmacro %}
""",
    "generate_schema_name.sql": """{# Use the Redshift schema names (e.g. integration_claims) verbatim as Unity Catalog schemas. #}
{% macro generate_schema_name(custom_schema_name, node) -%}
{{ custom_schema_name if custom_schema_name else target.schema }}
{%- endmacro %}
""",
    "tests/unique_combination_of_columns.sql": """{% test unique_combination_of_columns(model, combination_of_columns) %}
select {{ combination_of_columns | join(', ') }}, count(*) as n
from {{ model }}
group by {{ combination_of_columns | join(', ') }}
having count(*) > 1
{% endtest %}
""",
}


def _yaml(data) -> str:
    return yaml.safe_dump(data, sort_keys=False, width=120)


def _jinja_concat(sql: str) -> str:
    """'a >= {{ business_date() }}' -> "a >= " ~ business_date() (for use inside config())."""
    parts = re.split(r"\{\{\s*(.*?)\s*\}\}", sql)
    out = []
    for i, p in enumerate(parts):
        if i % 2:
            out.append(p)
        elif p:
            out.append('"' + p.replace('"', '\\"') + '"')
    return " ~ ".join(out)


def _projected(view_sql: str) -> list[str] | None:
    try:
        tree = sqlglot.parse_one(view_sql, read="redshift")
    except sqlglot.errors.SqlglotError:
        return None
    q = tree.expression if isinstance(tree, exp.Create) else tree
    while isinstance(q, exp.SetOperation):
        q = q.left
    if not isinstance(q, exp.Select) or any(isinstance(e, exp.Star) for e in q.expressions):
        return None
    return [e.alias_or_name for e in q.expressions]


class DbtGenerator:
    def __init__(self, inv: Inventory, cfg: Config, report: Report):
        self.inv, self.cfg, self.report = inv, cfg, report
        self.root = cfg.output_dir / "dbt"
        self.macros = {f.fqn: f.name for f in inv.functions.values()}
        self.models: dict[str, dict] = {}     # table fqn -> model metadata (used by orchestration)
        self.super_columns = {c.name for t in inv.tables.values() for c in t.columns if c.type.upper() == "SUPER"}

    # ------------------------------------------------------------------ helpers
    def layer(self, fqn: str) -> str | None:
        return self.inv.layer_of(fqn, self.cfg.layers)

    def sub(self, fqn: str) -> str:
        return self.inv.subdomain_of(fqn, self.cfg.layers)

    def resolve(self, fqn: str) -> str | None:
        layer = self.layer(fqn)
        if layer == self.cfg.source_layer and fqn in self.inv.tables:
            schema, name = fqn.split(".")
            return f"{{{{ source('{schema}', '{name}') }}}}"
        if fqn in self.inv.tables and layer:
            return f"{{{{ ref('{fqn.split('.')[1]}') }}}}"
        return None

    def write(self, rel: str, content: str) -> None:
        p = self.root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(content)

    def translate(self, obj: str, sql: str) -> str:
        tmpl = Templater(self.resolve, self.macros, self.super_columns)
        tr = to_databricks(sql, tmpl)
        for w in tr.warnings:
            self.report.add(obj, "translate", "warning", w)
        for e in tr.errors:
            self.report.add(obj, "translate", "needs_review", e)
        if not tr.ok:
            return f"-- TODO(migrator): automatic translation failed: {'; '.join(tr.errors)}\n{sql}"
        for t in self.inv.views.get(obj, None).refs if obj in self.inv.views else []:
            if not self.resolve(t):
                self.report.add(obj, "translate", "needs_review", f"reference to {t} has no dbt equivalent")
        return tr.sql

    def cluster_cols(self, t: Table, cols: list[str]) -> list[str]:
        out = []
        for c in t.sortkey + ([t.distkey] if t.distkey else []):
            if c in cols and c not in out:
                out.append(c)
        return out[:4]

    # ------------------------------------------------------------------ project
    def generate(self) -> None:
        self.gen_project_files()
        self.gen_udf_macros()
        self.gen_sources()
        for fqn, load in sorted(self.inv.loads.items()):
            if fqn in self.inv.tables:
                self.gen_model(self.inv.tables[fqn])
        self.gen_schema_yml()
        kinds = {}
        for m in self.models.values():
            kinds[m["strategy"]] = kinds.get(m["strategy"], 0) + 1
        self.report.stats["dbt project"] = {"models": len(self.models),
                                            "snapshots": sum(1 for m in self.models.values() if m.get("snapshot")),
                                            **{f"strategy: {k}": v for k, v in sorted(kinds.items())}}

    def gen_project_files(self) -> None:
        name = self.cfg.project_name
        model_cfg: dict = {}
        for layer in self.cfg.layers[1:]:
            subs = sorted({self.sub(t) for t in self.inv.tables if self.layer(t) == layer})
            model_cfg[layer] = {s: {"+schema": f"{layer}_{s}"} for s in subs}
        project = {
            "name": name, "version": "1.0.0", "config-version": 2, "profile": name,
            "model-paths": ["models"], "snapshot-paths": ["snapshots"], "macro-paths": ["macros"],
            "test-paths": ["tests"], "target-path": "target", "clean-targets": ["target", "dbt_packages"],
            "flags": {"require_explicit_package_overrides_for_builtin_materializations": False},
            "models": {name: {"+file_format": "delta", **model_cfg}},
        }
        self.write("dbt_project.yml", _yaml(project))
        db = self.cfg.databricks
        out = lambda tgt: {  # noqa: E731
            "type": "databricks",
            "catalog": f"{{{{ env_var('DATABRICKS_CATALOG', '{db.catalog}') }}}}",
            "schema": "dbt_" + tgt,
            "host": "{{ env_var('DATABRICKS_HOST', 'example.cloud.databricks.com') }}",
            "http_path": "{{ env_var('DATABRICKS_HTTP_PATH', '/sql/1.0/warehouses/placeholder') }}",
            "token": "{{ env_var('DATABRICKS_TOKEN', 'placeholder') }}",
            "threads": 8,
        }
        self.write("profiles.yml", _yaml({name: {"target": "dev", "outputs": {"dev": out("dev"), "prod": out("prod")}}}))
        self.write(".gitignore", "target/\ndbt_packages/\nlogs/\n")
        for rel, body in MACROS.items():
            self.write(f"macros/{rel}", body)

    def gen_udf_macros(self) -> None:
        for f in self.inv.functions.values():
            if f.language != "sql":
                self.report.add(f.fqn, "translate", "needs_review", f"{f.language} UDF needs manual port")
                continue
            body = re.sub(r"^\s*SELECT\s+", "", f.body.strip(), flags=re.I)
            args = [f"arg{i + 1}" for i in range(len(f.arg_types))]
            for i in range(len(args), 0, -1):
                body = body.replace(f"${i}", f"__arg{i}__")
            try:
                sql = scalar_to_databricks(body)
            except ValueError as e:
                self.report.add(f.fqn, "translate", "needs_review", str(e))
                continue
            for a in args:
                sql = re.sub(rf"`?__{a}__`?", f"({{{{ {a} }}}})", sql)
            self.write(f"macros/udfs/{f.name}.sql",
                       f"{{# Ported from Redshift UDF {f.fqn}({', '.join(f.arg_types)}) RETURNS {f.returns} #}}\n"
                       f"{{% macro {f.name}({', '.join(args)}) -%}}\n{sql}\n{{%- endmacro %}}\n")
            self.report.map(f.fqn, f"macros/udfs/{f.name}.sql")

    def gen_sources(self) -> None:
        by_schema: dict[str, list[Table]] = {}
        for t in self.inv.tables.values():
            if self.layer(t.fqn) == self.cfg.source_layer:
                by_schema.setdefault(t.schema, []).append(t)
        for schema, tables in sorted(by_schema.items()):
            src = {"name": schema, "schema": schema,
                   "loaded_at_field": "_load_ts",
                   "freshness": {"warn_after": {"count": 26, "period": "hour"}},
                   "tables": [{"name": t.name, "description": t.comment or "",
                               "columns": [{"name": c.name, "data_type": map_type(c.type, self.cfg.super_as_variant)}
                                           for c in t.columns]} for t in sorted(tables, key=lambda t: t.name)]}
            self.write(f"models/{self.cfg.source_layer}/{self.sub(tables[0].fqn)}/_sources.yml",
                       _yaml({"version": 2, "sources": [src]}))

    # ------------------------------------------------------------------ models
    def gen_model(self, t: Table) -> None:
        load = self.inv.loads[t.fqn]
        view = self.inv.view_for(t.fqn)
        layer, sub = self.layer(t.fqn), self.sub(t.fqn)
        path = f"models/{layer}/{sub}/{t.name}.sql"
        if not view:
            self.report.add(t.fqn, "translate", "error", "no source view found for table")
            return
        body = self.translate(view.fqn, view.sql)
        produced = _projected(view.sql) or [c.name for c in t.columns]
        plan: ProcPlan | None = None
        if load.kind == "procedure":
            plan = classify(self.inv.procedures[load.procedure], t.fqn, self.inv)
            for n in plan.notes:
                self.report.add(load.procedure, "procedures", "needs_review" if "LLM" in n or "tests" in n else "info", n)
        strategy = ({"full_refresh": "table", "delete_insert": "insert_overwrite"}.get(load.kind)
                    or {"full_refresh": "table"}.get(plan.pattern, plan.pattern))
        meta = {"name": t.name, "layer": layer, "subdomain": sub, "path": path, "strategy": strategy,
                "unique_key": plan.unique_key if plan else ([load.key] if load.key else []), "view": view.fqn}
        cols = [c for c in t.columns]
        select_cols, missing = [], []
        for c in cols:
            if c.name in produced:
                select_cols.append(c.name)
            elif c.name == "_batch_id":
                select_cols.append(f"{BATCH_ID_SQL} AS _batch_id")
            elif c.name == "_load_ts":
                select_cols.append("CURRENT_TIMESTAMP() AS _load_ts")
            else:
                missing.append(c)
        cfg: dict[str, str] = {}
        cluster = self.cluster_cols(t, [c.name for c in cols])

        if strategy == "scd2":
            snap = f"snap_{t.name}"
            snap_sql = (f"{{% snapshot {snap} %}}\n{{{{ config(target_schema='{t.schema}', unique_key='{plan.unique_key[0]}', "
                        f"strategy='check', check_cols={plan.check_cols!r}, file_format='delta') }}}}\n\n"
                        f"{body}\n\n{{% endsnapshot %}}\n")
            self.write(f"snapshots/{layer}/{sub}/{snap}.sql", snap_sql)
            mapped = []
            for c in missing:
                n, typ = c.name.lower(), c.type.upper()
                if c.identity:
                    mapped.append(f"XXHASH64(dbt_scd_id) AS {c.name}")
                elif "TIMESTAMP" in typ and re.search(r"from|start|valid_from", n):
                    mapped.append(f"dbt_valid_from AS {c.name}")
                elif "TIMESTAMP" in typ and re.search(r"_to$|end|valid_to", n):
                    mapped.append(f"COALESCE(dbt_valid_to, TIMESTAMP'9999-12-31 00:00:00') AS {c.name}")
                elif "BOOL" in typ and "current" in n:
                    mapped.append(f"dbt_valid_to IS NULL AS {c.name}")
                else:
                    mapped.append(f"CAST(NULL AS {map_type(c.type)}) AS {c.name}")
                    self.report.add(t.fqn, "translate", "needs_review", f"column {c.name} has no SCD2 mapping")
            sel = ",\n    ".join(select_cols + mapped).replace(f"{BATCH_ID_SQL} AS _batch_id", f"{BATCH_ID_SQL} AS _batch_id")
            sel = sel.replace("CURRENT_TIMESTAMP() AS _load_ts", "dbt_updated_at AS _load_ts")
            cfg = {"materialized": "'view'"}
            sql = f"SELECT\n    {sel}\nFROM {{{{ ref('{snap}') }}}}"
            meta.update(snapshot=snap, unique_key=[next((c.name for c in t.columns if c.identity), plan.unique_key[0])])
            self.report.map(load.procedure, f"snapshots/{layer}/{sub}/{snap}.sql + {path}")
        else:
            for c in missing:
                if not c.identity:
                    self.report.add(t.fqn, "translate", "needs_review", f"view does not produce column {c.name}")
            if any(c.identity for c in missing):
                select_cols.insert(0, "XXHASH64(" + ", ".join(meta["unique_key"] or produced[:1]) + f") AS "
                                   f"{next(c.name for c in missing if c.identity)}")
            src = f"(\n{body}\n) AS src"
            where = ""
            if strategy == "table":
                cfg = {"materialized": "'table'"}
            elif strategy == "insert_overwrite":
                cfg = {"materialized": "'incremental'", "incremental_strategy": "'insert_overwrite'",
                       "partition_by": repr([load.key])}
                cluster = []
            elif strategy == "merge":
                cfg = {"materialized": "'incremental'", "incremental_strategy": "'merge'",
                       "unique_key": repr(plan.unique_key if len(plan.unique_key) > 1 else plan.unique_key[0])}
                if plan.watermark_column:
                    w = plan.watermark_column
                    where = (f"\n{{% if is_incremental() %}}\nWHERE src.{w} > (SELECT COALESCE(MAX({w}), "
                             f"TIMESTAMP'1900-01-01') FROM {{{{ this }}}})\n{{% endif %}}")
            elif strategy == "window_reload":
                pred = expression_to_databricks(plan.replace_predicate)
                cfg = {"materialized": "'incremental'", "incremental_strategy": "'replace_where'",
                       "incremental_predicates": f"[{_jinja_concat(pred)}]"}
                filt = expression_to_databricks(plan.source_filter) if plan.source_filter else pred
                where = f"\n{{% if is_incremental() %}}\nWHERE {filt}\n{{% endif %}}"
            else:
                cfg = {"materialized": "'table'"}
                self.report.add(t.fqn, "translate", "needs_review",
                                f"{load.procedure}: unrecognised procedure pattern, materialised as table")
            sel = ",\n    ".join(select_cols)
            sql = f"SELECT\n    {sel}\nFROM {src}{where}"
            self.report.map(load.procedure or load.file, path)
        if cluster and cfg.get("materialized") != "'view'":
            cfg["liquid_clustered_by"] = repr(cluster)
        if layer and t.diststyle == "ALL":
            self.report.add(t.fqn, "translate", "info", "DISTSTYLE ALL dropped (Delta has no distribution styles)")
        conf = ",\n    ".join(f"{k}={v}" for k, v in cfg.items())
        header = (f"-- Migrated from Redshift {t.fqn} (view {view.fqn}"
                  f"{', procedure ' + load.procedure if load.procedure else ''}; load: {load.kind})\n")
        self.write(path, f"{header}{{{{ config(\n    {conf}\n) }}}}\n\n{sql}\n")
        self.report.map(t.fqn, path)
        self.report.map(view.fqn, path)
        self.models[t.fqn] = meta

    def gen_schema_yml(self) -> None:
        groups: dict[tuple, list] = {}
        for fqn, m in self.models.items():
            t = self.inv.tables[fqn]
            tests_cols = {}
            uk = m["unique_key"]
            if len(uk) == 1 and m["strategy"] in ("merge", "scd2"):
                tests_cols[uk[0]] = ["not_null", "unique"]
            entry = {"name": m["name"], "description": f"{t.comment or ''} (Redshift {fqn})".strip(),
                     "columns": [dict({"name": c.name, "data_type": map_type(c.type, self.cfg.super_as_variant)},
                                      **({"data_tests": tests_cols[c.name]} if c.name in tests_cols else {}))
                                 for c in t.columns]}
            if len(uk) > 1:
                entry["data_tests"] = [{"unique_combination_of_columns": {"combination_of_columns": uk}}]
            groups.setdefault((m["layer"], m["subdomain"]), []).append(entry)
        for (layer, sub), models in sorted(groups.items()):
            self.write(f"models/{layer}/{sub}/_models.yml",
                       _yaml({"version": 2, "models": sorted(models, key=lambda m: m["name"])}))
