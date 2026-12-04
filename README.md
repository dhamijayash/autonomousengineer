# autonomousengineer

Autonomous engineer for migrating a Redshift warehouse (data + SQL codebase) to Databricks as dbt artefacts.

This first step adds a **synthetic Redshift estate** to migrate from, since there is no live Redshift cluster.
The migration tool and Devin playbook will build on it.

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

## Development

```bash
pip install -r requirements-dev.txt
python tools/generate_estate.py   # regenerate after editing catalog/estate.yml
pytest -q tests                   # parse checks, catalog/view/Control-M consistency
```
