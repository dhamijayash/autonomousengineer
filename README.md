# autonomousengineer

Autonomous engineer for migrating a Redshift warehouse (data + SQL codebase) to Databricks as dbt artefacts.

- `redshift_estate/`: a **synthetic Redshift estate** (insurer, 6 subdomains × 3 layers, Control-M), since there is no live cluster.
- `migrator/`: the migration tool (`migrate` CLI).
- `databricks_project/`: the migrator's output for the synthetic estate (dbt project, Databricks SQL, Asset Bundle).
- `.devin/skills/redshift-to-databricks-migration/SKILL.md`: the Devin playbook that drives the tool.

## Synthetic estate: `INS_DWH` (insurer, `redshift_estate/`)

Six insurance subdomains, each with three layers (`ingestion_<sub>` → `integration_<sub>` → `insights_<sub>` schemas),
plus an `etl_control` schema for batch/job audit and watermarks.

| Subdomain | Code | Ingestion | Integration | Insights | Procs | Unloads | Source systems |
|---|---|---|---|---|---|---|---|
| Insurance-Customer | CUS | 4 | 3 | 2 | 2 | 1 | Broker Portal, Marketing Consent Hub, Salesforce CRM |
| Insurance-Policy | POL | 4 | 3 | 2 | 2 | 1 | Guidewire BillingCenter, Guidewire PolicyCenter |
| Insurance-Claims | CLM | 4 | 3 | 2 | 2 | 1 | Cat Modelling (RMS), Guidewire ClaimCenter |
| Insurance-Finance | FIN | 4 | 3 | 2 | 2 | 2 | Oracle EBS GL, SICS Reinsurance, Treasury (Bloomberg) |
| Insurance-Corporate | COR | 3 | 3 | 2 | 0 | 0 | Oracle EBS GL, Workday HCM |
| Insurance-Legal & Risk | LGR | 4 | 4 | 2 | 2 | 2 | ServiceNow IRM, Mitratech, SAS Fraud Framework |

### Layout

| Path | Contents | Source |
|---|---|---|
| `catalog/estate.yml` | Single source of truth: tables, columns, dist/sort keys, sources, load strategy, `depends_on`, unloads | hand-written |
| `views/<layer>/<sub>/` | Transform views (one per integration/insights table) using Redshift idioms: `NVL`, `DECODE`, `DATEADD`/`DATEDIFF`, `GETDATE`, `LISTAGG`, `::` casts, recursive CTEs, window functions | hand-written |
| `procedures/` | PL/pgSQL: SCD2 dims, `MERGE` upserts, watermark incrementals, delete/insert restatement, reconciliation checks, batch/job audit | hand-written |
| `udfs/` | SQL UDFs (fiscal quarter / fiscal year start) | hand-written |
| `ddl/` | `CREATE SCHEMA`, `CREATE TABLE` with `DISTSTYLE`/`DISTKEY`/`SORTKEY`/`ENCODE`/`IDENTITY`/`SUPER`, grants | generated |
| `copy/<sub>/` | `COPY` from S3 (CSV/GZIP, JSON + jsonpaths, Parquet, manifests) into ingestion tables | generated |
| `loads/<layer>/<sub>/` | Per-table load scripts: `CALL` procedure, full refresh, or delete/insert from the view | generated |
| `unload/<sub>/` | `UNLOAD` from insights to S3 (partitioned Parquet, regulatory CSV) | generated |
| `orchestration/controlm/json/` | Control-M Automation API folders (one per subdomain + `INS_DWH_CONTROL`) | generated |
| `orchestration/controlm/xml/INS_DWH.xml` | Same jobs as a classic Control-M XML (`DEFTABLE`/`SMART_FOLDER`) export | generated |
| `orchestration/dependencies/` | Job dependency YAML/TSV, object lineage, Mermaid dependency graph | generated |
| `orchestration/scripts/` | `run_redshift_sql.sh`, `check_upstream.sh`, `batch_control.sh` (psql wrappers called by Control-M) | hand-written |
| `deploy_manifest.txt` | Execution order for a clean deploy of all DDL/UDFs/views/procedures | generated |

### Daily batch flow

`INS_DWH_OPEN_BATCH` → per subdomain: `COPY` jobs → integration loads → insights loads → `UNLOAD` → `<CODE>_END_OF_DAY`
→ `INS_DWH_CLOSE_BATCH`. Cross-subdomain dependencies (e.g. policy → claims → finance / legal & risk) are Control-M
conditions and are re-checked at runtime against `etl_control.job_run_log` by `check_upstream.sh`.
See `redshift_estate/orchestration/dependencies/dependency_graph.md`.

Control-M commands look like:

```
%%SCRIPT_HOME/bin/run_redshift_sql.sh -j CLM_INT_LOAD_CLAIM -f loads/integration/claims/load_claim.sql -d %%$ODATE -o integration_claims.claim
```

`${BATCH_ID}`, `${BUSINESS_DATE}` and `${REDSHIFT_IAM_ROLE}` placeholders are substituted at runtime.
`DRY_RUN=1 SQL_HOME=redshift_estate redshift_estate/orchestration/scripts/run_redshift_sql.sh ...` prints the rendered SQL.

## Migrator (`migrator/`, `migrate` CLI)

```bash
python -m venv .venv && . .venv/bin/activate
pip install -r requirements-dev.txt && pip install -e .     # add .[live] for real connections
migrate run-all              # offline: discover -> translate -> validate (dbt parse)
```

| Command | What it does | Needs credentials |
|---|---|---|
| `migrate discover` | Inventories DDL, views, procedures, UDFs, COPY/UNLOAD, load scripts and Control-M into `reports/inventory.json` | no |
| `migrate translate` | Generates the dbt-databricks project, Databricks SQL, Asset Bundle and data-migration scripts | no |
| `migrate validate [--compile] [--data]` | Parses all generated SQL, runs `dbt parse` (or `dbt compile`) with an LLM fix loop; `--data` compares row counts and numeric checksums | `--compile`/`--data` only |
| `migrate load [--execute]` | Historical data: Redshift `UNLOAD` to S3 Parquet, then `COPY INTO` Delta; resumable via `migration/state.json`; seeds dbt snapshots with SCD2 history | `--execute` only |
| `migrate deploy [--execute] [--run-job]` | `dbt build`, `databricks bundle validate/deploy` (optionally runs the job) | `--execute` only |
| `migrate run-all [--execute]` | All of the above in order; exits non-zero if validation fails | `--execute` only |

Configuration is `migrator.yml`; secrets are read from environment variables (`REDSHIFT_*`, `DATABRICKS_*`,
`MIGRATOR_LLM_*`). The LLM fallback (OpenAI or Anthropic) is off unless `MIGRATOR_LLM_PROVIDER` and `MIGRATOR_LLM_API_KEY` are set.

### Translation rules

| Redshift | Databricks / dbt |
|---|---|
| Ingestion-layer tables | dbt `source()`s (`_sources.yml` with types and freshness) + Delta DDL in `sql/setup/` |
| Transform view + load script/procedure | One dbt model per target table; views are inlined, relations become `ref()`/`source()` |
| Full-refresh load / `TRUNCATE` + insert | `materialized='table'` |
| Delete/insert by business date | `incremental` + `insert_overwrite` partitioned by the date |
| `MERGE` / delete-using-staging upsert | `incremental` + `merge` on the detected unique key; watermark → `is_incremental()` filter |
| Delete window + insert window | `incremental` + `replace_where` with the translated predicate |
| SCD2 procedure (expire + insert) | dbt snapshot (`check` on the hash column) + model mapping `dbt_valid_from/to` to `effective_from/to`, `is_current` |
| SQL UDFs | dbt macros (`macros/udfs/`) |
| `DISTKEY`/`SORTKEY` | `liquid_clustered_by` (sort keys first, then dist key); `DISTSTYLE`/`ENCODE` dropped |
| `IDENTITY` surrogate keys | `XXHASH64` of the business key / `dbt_scd_id` (identity columns in migrated DDL) |
| `SUPER` | `STRING` (JSON) or `VARIANT` (`super_as_variant: true`) |
| `NVL`, `DECODE`, `GETDATE`, `TRUNC(ts)`, `DATEADD`, `::`, `INT / INT` | `COALESCE`, `CASE`, `CURRENT_TIMESTAMP()`, `CAST(... AS DATE)`, `DATE_ADD`, `CAST`, `DIV` |
| `COPY` from S3 | `COPY INTO` (idempotent, CSV/JSON/Parquet options mapped, partition date from file path) |
| `UNLOAD` | `INSERT OVERWRITE DIRECTORY` (partitioned unloads flagged) |
| Control-M jobs, conditions, schedule, reruns | One Databricks job in an Asset Bundle: SQL/dbt tasks, `depends_on`, Quartz cron (paused), `max_retries`; control jobs dropped |
| `RAISE EXCEPTION` checks, retention purges, JSONPaths | Reported as `needs_review` in `reports/migration_report.md` |

`tests/test_migrator.py` runs the whole pipeline offline and fails if `databricks_project/` is stale
(re-run `migrate translate` and commit after changing the migrator or the estate).

## Development

```bash
pip install -r requirements-dev.txt
python tools/generate_estate.py   # regenerate after editing catalog/estate.yml
pytest -q tests                   # parse checks, catalog/view/Control-M consistency
```
