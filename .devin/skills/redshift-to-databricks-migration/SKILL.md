---
name: redshift-to-databricks-migration
description: Migrate a Redshift warehouse (SQL codebase, data and Control-M orchestration) to Databricks as a dbt-databricks project and Asset Bundle using the `migrate` CLI in dhamijayash/autonomousengineer. Use when asked to migrate, translate or validate Redshift objects for Databricks.
---

# Redshift → Databricks (dbt) migration

## Overview
Drive the `migrate` CLI end to end: inventory the Redshift estate, generate dbt models / Databricks SQL / an Asset Bundle,
fix everything the rule-based translator flags, move and reconcile the data, and deploy. Offline mode (no credentials) works
against `redshift_estate/` and must always pass before anything touches live systems.

## What's needed from the user
- Source: a folder of Redshift SQL in the `redshift_estate/` layout (DDL, views, procedures, udfs, copy, unload, loads,
  Control-M JSON) — or the synthetic estate already in the repo.
- For live runs only (ask; never commit): `REDSHIFT_HOST/USER/PASSWORD`, `REDSHIFT_IAM_ROLE`, `DATABRICKS_HOST/TOKEN/HTTP_PATH/WAREHOUSE_ID`,
  `DATABRICKS_CATALOG`, an S3 migration bucket readable by Databricks, optional `MIGRATOR_LLM_PROVIDER` + `MIGRATOR_LLM_API_KEY`.
- Scope: whole estate or a list of subdomains/tables; target (`dev`/`prod`).

## Procedure
1. Set up: `python -m venv .venv && . .venv/bin/activate && pip install -r requirements-dev.txt && pip install -e .[live]`; point `source_dir` in `migrator.yml` at the estate.
2. Discover: `migrate discover`. Check `databricks_project/reports/inventory.json` counts against the source folder and fix parser gaps in `migrator/inventory.py` if any object is missing or `issues` is non-empty.
3. Translate: `migrate translate`, then read `databricks_project/reports/migration_report.md`.
4. Resolve every `needs_review`/`error` finding. Fix the rule in `migrator/` when the pattern can recur (procedure pattern, function mapping, COPY option); otherwise hand-edit the generated file and note it in the report. Typical items: `RAISE EXCEPTION` checks → dbt tests in `_models.yml`; JSONPaths → explicit JSON field mapping in the `COPY INTO` SELECT; MANIFEST loads → `s3.prefix_overrides`; unrecognised procedures → incremental model by hand (or LLM).
5. Review warnings that change semantics: `INITCAP` delimiters, recursive CTEs (need DBR 17+ / current SQL warehouse), unpartitioned exports.
6. Validate offline: `migrate validate` and `pytest -q tests` until green (includes `dbt parse` and the stale-output check). Re-run `migrate translate` and commit `databricks_project/` after any migrator change.
7. If credentials are provided: `migrate validate --compile`, then `migrate load --execute --table <schema.table>` on one small table, then the rest (`migrate load --execute`; it resumes from `migration/state.json`).
8. Reconcile: `migrate validate --data`. Every table must match on row count and numeric checksums; investigate mismatches before deploying.
9. Deploy: `migrate deploy --execute --target dev` (dbt build + bundle deploy; the job schedule stays PAUSED). Only run `--run-job` or `--target prod` when the user asks.
10. Deliver: open a PR with the migrator changes and regenerated `databricks_project/`; summarise the remaining findings from `migration_report.md` and the reconciliation result.

## Specifications
- One dbt model per Redshift integration/insights table, ingestion tables as `source()`s, no hard-coded Redshift schema names in models.
- No Redshift-only syntax (`NVL`, `DECODE`, `GETDATE`, `DISTKEY`, `::` …) in generated SQL.
- Control-M dependencies preserved as Databricks task `depends_on`; every Control-M load/copy/unload job has a task.
- `migrate validate` exits 0; `pytest -q tests` passes; live runs: data checks show all tables matching.

## Advice and pointers
- Run everything offline first; live commands need `--execute`, which avoids accidental writes.
- The LLM fix loop rewrites files only after `dbt parse/compile` fails and only when configured; review every LLM rewrite (they are flagged as warnings).
- SCD2 history is preserved by seeding dbt snapshots from the migrated dimension (`migration/post_load/seed_*.sql`, run automatically by `migrate load --execute`).
- `etl_control` tables are not migrated: Databricks job runs replace batch/job audit.

## Forbidden actions
- Committing credentials or real hostnames; writing secrets into `migrator.yml` (use env vars).
- Deploying to `prod`, unpausing the job schedule, or running `UNLOAD`/`COPY INTO` against production without explicit user approval.
- Hiding findings: never delete entries from the report or mark untranslated SQL as done.
