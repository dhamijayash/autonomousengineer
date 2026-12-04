# Redshift -> Databricks migration report

## Inventory

| Object type | Count |
|---|---|
| tables | 57 |
| views | 31 |
| procedures | 15 |
| functions | 2 |
| copies | 23 |
| unloads | 7 |
| loads | 31 |
| jobs | 69 |

## dbt project

| Metric | Value |
|---|---|
| models | 31 |
| snapshots | 2 |
| strategy: insert_overwrite | 5 |
| strategy: merge | 3 |
| strategy: scd2 | 2 |
| strategy: table | 17 |
| strategy: window_reload | 4 |

## databricks sql

| Metric | Value |
|---|---|
| ingestion COPY INTO | 23 |
| exports | 7 |
| schemas | 19 |

## orchestration

| Metric | Value |
|---|---|
| control-m jobs | 69 |
| databricks tasks | 61 |
| dropped control jobs | 8 |
| schedule | 0 30 1 ? * * |

## data migration

| Metric | Value |
|---|---|
| tables | 54 |
| snapshot seeds | 2 |

## validation

| Metric | Value |
|---|---|
| dbt parse | passed (attempt 1) |

## Findings

info: 38 | warning: 12 | needs_review: 2 | error: 0

### needs_review (2)

| Object | Stage | Detail |
|---|---|---|
| `insights_finance.sp_load_loss_ratio_monthly` | procedures | contains RAISE EXCEPTION data checks: re-implement as dbt tests |
| `ingestion_policy.raw_endorsement` | ingestion | JSONPaths mapping (s3://insdwh-config-prod/jsonpaths/raw_endorsement.jsonpaths) not applied: map JSON fields in the SELECT |

### warning (12)

| Object | Stage | Detail |
|---|---|---|
| `integration_corporate.v_dim_employee` | translate | INITCAP does not support custom delimiters |
| `integration_corporate.v_dim_org_unit` | translate | recursive CTE: requires Databricks Runtime 17.0+ / current SQL warehouse channel |
| `integration_customer.v_customer_address` | translate | INITCAP does not support custom delimiters |
| `integration_customer.v_dim_broker` | translate | INITCAP does not support custom delimiters |
| `integration_customer.v_dim_customer` | translate | INITCAP does not support custom delimiters |
| `integration_finance.v_dim_gl_account` | translate | recursive CTE: requires Databricks Runtime 17.0+ / current SQL warehouse channel |
| `integration_finance.v_dim_gl_account` | translate | INITCAP does not support custom delimiters |
| `insights_claims.claims_kpi_daily` | export | UNLOAD PARTITION BY (kpi_date) not supported by INSERT OVERWRITE DIRECTORY; export is unpartitioned (use a Delta share or a partitioned external table) |
| `insights_customer.customer_360` | export | UNLOAD PARTITION BY (as_of_date) not supported by INSERT OVERWRITE DIRECTORY; export is unpartitioned (use a Delta share or a partitioned external table) |
| `insights_finance.loss_ratio_monthly` | export | UNLOAD PARTITION BY (accounting_period) not supported by INSERT OVERWRITE DIRECTORY; export is unpartitioned (use a Delta share or a partitioned external table) |
| `insights_legal_risk.claims_fraud_exposure` | export | UNLOAD PARTITION BY (month_start) not supported by INSERT OVERWRITE DIRECTORY; export is unpartitioned (use a Delta share or a partitioned external table) |
| `insights_policy.written_premium_monthly` | export | UNLOAD PARTITION BY (accounting_period) not supported by INSERT OVERWRITE DIRECTORY; export is unpartitioned (use a Delta share or a partitioned external table) |

### info (38)

| Object | Stage | Detail |
|---|---|---|
| `insights_customer.sp_load_customer_360` | procedures | contains a retention purge: schedule as a Delta maintenance job (not a model concern) |
| `integration_claims.sp_merge_claim` | procedures | delete/insert upsert mapped to MERGE on unique key; staging filter dropped (full compare) |
| `integration_corporate.dim_cost_centre` | translate | DISTSTYLE ALL dropped (Delta has no distribution styles) |
| `integration_corporate.dim_org_unit` | translate | DISTSTYLE ALL dropped (Delta has no distribution styles) |
| `integration_customer.dim_broker` | translate | DISTSTYLE ALL dropped (Delta has no distribution styles) |
| `integration_finance.dim_gl_account` | translate | DISTSTYLE ALL dropped (Delta has no distribution styles) |
| `integration_legal_risk.regulatory_breach` | translate | DISTSTYLE ALL dropped (Delta has no distribution styles) |
| `integration_legal_risk.risk_register` | translate | DISTSTYLE ALL dropped (Delta has no distribution styles) |
| `ingestion_claims.raw_catastrophe_event` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_claims.raw_claim_header` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_claims.raw_claim_reserve` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_claims.raw_claim_transaction` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_corporate.raw_cost_centre` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_corporate.raw_employee` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_corporate.raw_org_unit` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_customer.raw_broker` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_customer.raw_party` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_customer.raw_party_address` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_customer.raw_party_consent` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_finance.raw_fx_rate` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_finance.raw_gl_account` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_finance.raw_gl_journal` | ingestion | GZIP is auto-detected from file extensions by COPY INTO |
| `ingestion_finance.raw_gl_journal` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_legal_risk.raw_fraud_alert` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_legal_risk.raw_litigation_case` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_legal_risk.raw_regulatory_breach` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_policy.raw_endorsement` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `ingestion_policy.raw_policy` | ingestion | TRUNCATECOLUMNS dropped: Delta STRING has no length limit |
| `insights_finance.combined_ratio_quarterly` | export | dated UNLOAD path replaced with a 'latest/' directory |
| `insights_legal_risk.regulatory_risk_dashboard` | export | dated UNLOAD path replaced with a 'latest/' directory |
| `CLM_END_OF_DAY` | orchestration | Control-M control job dropped (batch audit is native in Databricks job runs) |
| `INS_DWH_OPEN_BATCH` | orchestration | Control-M control job dropped (batch audit is native in Databricks job runs) |
| `INS_DWH_CLOSE_BATCH` | orchestration | Control-M control job dropped (batch audit is native in Databricks job runs) |
| `COR_END_OF_DAY` | orchestration | Control-M control job dropped (batch audit is native in Databricks job runs) |
| `CUS_END_OF_DAY` | orchestration | Control-M control job dropped (batch audit is native in Databricks job runs) |
| `FIN_END_OF_DAY` | orchestration | Control-M control job dropped (batch audit is native in Databricks job runs) |
| `LGR_END_OF_DAY` | orchestration | Control-M control job dropped (batch audit is native in Databricks job runs) |
| `POL_END_OF_DAY` | orchestration | Control-M control job dropped (batch audit is native in Databricks job runs) |

## Artefact map

| Redshift object | Databricks artefact |
|---|---|
| `controlm:CLM_ING_COPY_RAW_CATASTROPHE_EVENT` | `resources/ins_dwh_daily_batch.job.yml#clm_ing_copy_raw_catastrophe_event` |
| `controlm:CLM_ING_COPY_RAW_CLAIM_HEADER` | `resources/ins_dwh_daily_batch.job.yml#clm_ing_copy_raw_claim_header` |
| `controlm:CLM_ING_COPY_RAW_CLAIM_RESERVE` | `resources/ins_dwh_daily_batch.job.yml#clm_ing_copy_raw_claim_reserve` |
| `controlm:CLM_ING_COPY_RAW_CLAIM_TRANSACTION` | `resources/ins_dwh_daily_batch.job.yml#clm_ing_copy_raw_claim_transaction` |
| `controlm:CLM_INS_LOAD_CLAIMS_KPI_DAILY` | `resources/ins_dwh_daily_batch.job.yml#clm_ins_load_claims_kpi_daily` |
| `controlm:CLM_INS_LOAD_CLAIMS_LOSS_TRIANGLE` | `resources/ins_dwh_daily_batch.job.yml#clm_ins_load_claims_loss_triangle` |
| `controlm:CLM_INS_UNLOAD_CLAIMS_KPI_DAILY` | `resources/ins_dwh_daily_batch.job.yml#clm_ins_unload_claims_kpi_daily` |
| `controlm:CLM_INT_LOAD_CLAIM` | `resources/ins_dwh_daily_batch.job.yml#clm_int_load_claim` |
| `controlm:CLM_INT_LOAD_CLAIM_RESERVE_SNAPSHOT` | `resources/ins_dwh_daily_batch.job.yml#clm_int_load_claim_reserve_snapshot` |
| `controlm:CLM_INT_LOAD_CLAIM_TRANSACTION` | `resources/ins_dwh_daily_batch.job.yml#clm_int_load_claim_transaction` |
| `controlm:COR_ING_COPY_RAW_COST_CENTRE` | `resources/ins_dwh_daily_batch.job.yml#cor_ing_copy_raw_cost_centre` |
| `controlm:COR_ING_COPY_RAW_EMPLOYEE` | `resources/ins_dwh_daily_batch.job.yml#cor_ing_copy_raw_employee` |
| `controlm:COR_ING_COPY_RAW_ORG_UNIT` | `resources/ins_dwh_daily_batch.job.yml#cor_ing_copy_raw_org_unit` |
| `controlm:COR_INS_LOAD_EXPENSE_BY_COST_CENTRE` | `resources/ins_dwh_daily_batch.job.yml#cor_ins_load_expense_by_cost_centre` |
| `controlm:COR_INS_LOAD_HEADCOUNT_BY_UNIT` | `resources/ins_dwh_daily_batch.job.yml#cor_ins_load_headcount_by_unit` |
| `controlm:COR_INT_LOAD_DIM_COST_CENTRE` | `resources/ins_dwh_daily_batch.job.yml#cor_int_load_dim_cost_centre` |
| `controlm:COR_INT_LOAD_DIM_EMPLOYEE` | `resources/ins_dwh_daily_batch.job.yml#cor_int_load_dim_employee` |
| `controlm:COR_INT_LOAD_DIM_ORG_UNIT` | `resources/ins_dwh_daily_batch.job.yml#cor_int_load_dim_org_unit` |
| `controlm:CUS_ING_COPY_RAW_BROKER` | `resources/ins_dwh_daily_batch.job.yml#cus_ing_copy_raw_broker` |
| `controlm:CUS_ING_COPY_RAW_PARTY` | `resources/ins_dwh_daily_batch.job.yml#cus_ing_copy_raw_party` |
| `controlm:CUS_ING_COPY_RAW_PARTY_ADDRESS` | `resources/ins_dwh_daily_batch.job.yml#cus_ing_copy_raw_party_address` |
| `controlm:CUS_ING_COPY_RAW_PARTY_CONSENT` | `resources/ins_dwh_daily_batch.job.yml#cus_ing_copy_raw_party_consent` |
| `controlm:CUS_INS_LOAD_BROKER_PERFORMANCE` | `resources/ins_dwh_daily_batch.job.yml#cus_ins_load_broker_performance` |
| `controlm:CUS_INS_LOAD_CUSTOMER_360` | `resources/ins_dwh_daily_batch.job.yml#cus_ins_load_customer_360` |
| `controlm:CUS_INS_UNLOAD_CUSTOMER_360` | `resources/ins_dwh_daily_batch.job.yml#cus_ins_unload_customer_360` |
| `controlm:CUS_INT_LOAD_CUSTOMER_ADDRESS` | `resources/ins_dwh_daily_batch.job.yml#cus_int_load_customer_address` |
| `controlm:CUS_INT_LOAD_DIM_BROKER` | `resources/ins_dwh_daily_batch.job.yml#cus_int_load_dim_broker` |
| `controlm:CUS_INT_LOAD_DIM_CUSTOMER` | `resources/ins_dwh_daily_batch.job.yml#cus_int_load_dim_customer` |
| `controlm:FIN_ING_COPY_RAW_FX_RATE` | `resources/ins_dwh_daily_batch.job.yml#fin_ing_copy_raw_fx_rate` |
| `controlm:FIN_ING_COPY_RAW_GL_ACCOUNT` | `resources/ins_dwh_daily_batch.job.yml#fin_ing_copy_raw_gl_account` |
| `controlm:FIN_ING_COPY_RAW_GL_JOURNAL` | `resources/ins_dwh_daily_batch.job.yml#fin_ing_copy_raw_gl_journal` |
| `controlm:FIN_ING_COPY_RAW_REINSURANCE_TREATY` | `resources/ins_dwh_daily_batch.job.yml#fin_ing_copy_raw_reinsurance_treaty` |
| `controlm:FIN_INS_LOAD_COMBINED_RATIO_QUARTERLY` | `resources/ins_dwh_daily_batch.job.yml#fin_ins_load_combined_ratio_quarterly` |
| `controlm:FIN_INS_LOAD_LOSS_RATIO_MONTHLY` | `resources/ins_dwh_daily_batch.job.yml#fin_ins_load_loss_ratio_monthly` |
| `controlm:FIN_INS_UNLOAD_COMBINED_RATIO_QUARTERLY` | `resources/ins_dwh_daily_batch.job.yml#fin_ins_unload_combined_ratio_quarterly` |
| `controlm:FIN_INS_UNLOAD_LOSS_RATIO_MONTHLY` | `resources/ins_dwh_daily_batch.job.yml#fin_ins_unload_loss_ratio_monthly` |
| `controlm:FIN_INT_LOAD_DIM_GL_ACCOUNT` | `resources/ins_dwh_daily_batch.job.yml#fin_int_load_dim_gl_account` |
| `controlm:FIN_INT_LOAD_GL_JOURNAL_LINE` | `resources/ins_dwh_daily_batch.job.yml#fin_int_load_gl_journal_line` |
| `controlm:FIN_INT_LOAD_REINSURANCE_CESSION` | `resources/ins_dwh_daily_batch.job.yml#fin_int_load_reinsurance_cession` |
| `controlm:LGR_ING_COPY_RAW_FRAUD_ALERT` | `resources/ins_dwh_daily_batch.job.yml#lgr_ing_copy_raw_fraud_alert` |
| `controlm:LGR_ING_COPY_RAW_LITIGATION_CASE` | `resources/ins_dwh_daily_batch.job.yml#lgr_ing_copy_raw_litigation_case` |
| `controlm:LGR_ING_COPY_RAW_REGULATORY_BREACH` | `resources/ins_dwh_daily_batch.job.yml#lgr_ing_copy_raw_regulatory_breach` |
| `controlm:LGR_ING_COPY_RAW_RISK_REGISTER` | `resources/ins_dwh_daily_batch.job.yml#lgr_ing_copy_raw_risk_register` |
| `controlm:LGR_INS_LOAD_CLAIMS_FRAUD_EXPOSURE` | `resources/ins_dwh_daily_batch.job.yml#lgr_ins_load_claims_fraud_exposure` |
| `controlm:LGR_INS_LOAD_REGULATORY_RISK_DASHBOARD` | `resources/ins_dwh_daily_batch.job.yml#lgr_ins_load_regulatory_risk_dashboard` |
| `controlm:LGR_INS_UNLOAD_CLAIMS_FRAUD_EXPOSURE` | `resources/ins_dwh_daily_batch.job.yml#lgr_ins_unload_claims_fraud_exposure` |
| `controlm:LGR_INS_UNLOAD_REGULATORY_RISK_DASHBOARD` | `resources/ins_dwh_daily_batch.job.yml#lgr_ins_unload_regulatory_risk_dashboard` |
| `controlm:LGR_INT_LOAD_FRAUD_ALERT` | `resources/ins_dwh_daily_batch.job.yml#lgr_int_load_fraud_alert` |
| `controlm:LGR_INT_LOAD_LITIGATION_CASE` | `resources/ins_dwh_daily_batch.job.yml#lgr_int_load_litigation_case` |
| `controlm:LGR_INT_LOAD_REGULATORY_BREACH` | `resources/ins_dwh_daily_batch.job.yml#lgr_int_load_regulatory_breach` |
| `controlm:LGR_INT_LOAD_RISK_REGISTER` | `resources/ins_dwh_daily_batch.job.yml#lgr_int_load_risk_register` |
| `controlm:POL_ING_COPY_RAW_ENDORSEMENT` | `resources/ins_dwh_daily_batch.job.yml#pol_ing_copy_raw_endorsement` |
| `controlm:POL_ING_COPY_RAW_POLICY` | `resources/ins_dwh_daily_batch.job.yml#pol_ing_copy_raw_policy` |
| `controlm:POL_ING_COPY_RAW_POLICY_COVERAGE` | `resources/ins_dwh_daily_batch.job.yml#pol_ing_copy_raw_policy_coverage` |
| `controlm:POL_ING_COPY_RAW_PREMIUM_TRANSACTION` | `resources/ins_dwh_daily_batch.job.yml#pol_ing_copy_raw_premium_transaction` |
| `controlm:POL_INS_LOAD_POLICY_INFORCE_SNAPSHOT` | `resources/ins_dwh_daily_batch.job.yml#pol_ins_load_policy_inforce_snapshot` |
| `controlm:POL_INS_LOAD_WRITTEN_PREMIUM_MONTHLY` | `resources/ins_dwh_daily_batch.job.yml#pol_ins_load_written_premium_monthly` |
| `controlm:POL_INS_UNLOAD_WRITTEN_PREMIUM_MONTHLY` | `resources/ins_dwh_daily_batch.job.yml#pol_ins_unload_written_premium_monthly` |
| `controlm:POL_INT_LOAD_DIM_POLICY` | `resources/ins_dwh_daily_batch.job.yml#pol_int_load_dim_policy` |
| `controlm:POL_INT_LOAD_POLICY_COVERAGE` | `resources/ins_dwh_daily_batch.job.yml#pol_int_load_policy_coverage` |
| `controlm:POL_INT_LOAD_PREMIUM_TRANSACTION` | `resources/ins_dwh_daily_batch.job.yml#pol_int_load_premium_transaction` |
| `copy/claims/copy_raw_catastrophe_event.sql` | `sql/ingestion/claims/copy_into_raw_catastrophe_event.sql` |
| `copy/claims/copy_raw_claim_header.sql` | `sql/ingestion/claims/copy_into_raw_claim_header.sql` |
| `copy/claims/copy_raw_claim_reserve.sql` | `sql/ingestion/claims/copy_into_raw_claim_reserve.sql` |
| `copy/claims/copy_raw_claim_transaction.sql` | `sql/ingestion/claims/copy_into_raw_claim_transaction.sql` |
| `copy/corporate/copy_raw_cost_centre.sql` | `sql/ingestion/corporate/copy_into_raw_cost_centre.sql` |
| `copy/corporate/copy_raw_employee.sql` | `sql/ingestion/corporate/copy_into_raw_employee.sql` |
| `copy/corporate/copy_raw_org_unit.sql` | `sql/ingestion/corporate/copy_into_raw_org_unit.sql` |
| `copy/customer/copy_raw_broker.sql` | `sql/ingestion/customer/copy_into_raw_broker.sql` |
| `copy/customer/copy_raw_party.sql` | `sql/ingestion/customer/copy_into_raw_party.sql` |
| `copy/customer/copy_raw_party_address.sql` | `sql/ingestion/customer/copy_into_raw_party_address.sql` |
| `copy/customer/copy_raw_party_consent.sql` | `sql/ingestion/customer/copy_into_raw_party_consent.sql` |
| `copy/finance/copy_raw_fx_rate.sql` | `sql/ingestion/finance/copy_into_raw_fx_rate.sql` |
| `copy/finance/copy_raw_gl_account.sql` | `sql/ingestion/finance/copy_into_raw_gl_account.sql` |
| `copy/finance/copy_raw_gl_journal.sql` | `sql/ingestion/finance/copy_into_raw_gl_journal.sql` |
| `copy/finance/copy_raw_reinsurance_treaty.sql` | `sql/ingestion/finance/copy_into_raw_reinsurance_treaty.sql` |
| `copy/legal_risk/copy_raw_fraud_alert.sql` | `sql/ingestion/legal_risk/copy_into_raw_fraud_alert.sql` |
| `copy/legal_risk/copy_raw_litigation_case.sql` | `sql/ingestion/legal_risk/copy_into_raw_litigation_case.sql` |
| `copy/legal_risk/copy_raw_regulatory_breach.sql` | `sql/ingestion/legal_risk/copy_into_raw_regulatory_breach.sql` |
| `copy/legal_risk/copy_raw_risk_register.sql` | `sql/ingestion/legal_risk/copy_into_raw_risk_register.sql` |
| `copy/policy/copy_raw_endorsement.sql` | `sql/ingestion/policy/copy_into_raw_endorsement.sql` |
| `copy/policy/copy_raw_policy.sql` | `sql/ingestion/policy/copy_into_raw_policy.sql` |
| `copy/policy/copy_raw_policy_coverage.sql` | `sql/ingestion/policy/copy_into_raw_policy_coverage.sql` |
| `copy/policy/copy_raw_premium_transaction.sql` | `sql/ingestion/policy/copy_into_raw_premium_transaction.sql` |
| `etl_control.f_fiscal_quarter` | `macros/udfs/f_fiscal_quarter.sql` |
| `etl_control.f_fiscal_year_start` | `macros/udfs/f_fiscal_year_start.sql` |
| `insights_claims.claims_kpi_daily` | `models/insights/claims/claims_kpi_daily.sql` |
| `insights_claims.claims_loss_triangle` | `models/insights/claims/claims_loss_triangle.sql` |
| `insights_claims.sp_load_claims_kpi_daily` | `models/insights/claims/claims_kpi_daily.sql` |
| `insights_claims.v_claims_kpi_daily` | `models/insights/claims/claims_kpi_daily.sql` |
| `insights_claims.v_claims_loss_triangle` | `models/insights/claims/claims_loss_triangle.sql` |
| `insights_corporate.expense_by_cost_centre` | `models/insights/corporate/expense_by_cost_centre.sql` |
| `insights_corporate.headcount_by_unit` | `models/insights/corporate/headcount_by_unit.sql` |
| `insights_corporate.v_expense_by_cost_centre` | `models/insights/corporate/expense_by_cost_centre.sql` |
| `insights_corporate.v_headcount_by_unit` | `models/insights/corporate/headcount_by_unit.sql` |
| `insights_customer.broker_performance` | `models/insights/customer/broker_performance.sql` |
| `insights_customer.customer_360` | `models/insights/customer/customer_360.sql` |
| `insights_customer.sp_load_customer_360` | `models/insights/customer/customer_360.sql` |
| `insights_customer.v_broker_performance` | `models/insights/customer/broker_performance.sql` |
| `insights_customer.v_customer_360` | `models/insights/customer/customer_360.sql` |
| `insights_finance.combined_ratio_quarterly` | `models/insights/finance/combined_ratio_quarterly.sql` |
| `insights_finance.loss_ratio_monthly` | `models/insights/finance/loss_ratio_monthly.sql` |
| `insights_finance.sp_load_loss_ratio_monthly` | `models/insights/finance/loss_ratio_monthly.sql` |
| `insights_finance.v_combined_ratio_quarterly` | `models/insights/finance/combined_ratio_quarterly.sql` |
| `insights_finance.v_loss_ratio_monthly` | `models/insights/finance/loss_ratio_monthly.sql` |
| `insights_legal_risk.claims_fraud_exposure` | `models/insights/legal_risk/claims_fraud_exposure.sql` |
| `insights_legal_risk.regulatory_risk_dashboard` | `models/insights/legal_risk/regulatory_risk_dashboard.sql` |
| `insights_legal_risk.sp_load_claims_fraud_exposure` | `models/insights/legal_risk/claims_fraud_exposure.sql` |
| `insights_legal_risk.v_claims_fraud_exposure` | `models/insights/legal_risk/claims_fraud_exposure.sql` |
| `insights_legal_risk.v_regulatory_risk_dashboard` | `models/insights/legal_risk/regulatory_risk_dashboard.sql` |
| `insights_policy.policy_inforce_snapshot` | `models/insights/policy/policy_inforce_snapshot.sql` |
| `insights_policy.v_policy_inforce_snapshot` | `models/insights/policy/policy_inforce_snapshot.sql` |
| `insights_policy.v_written_premium_monthly` | `models/insights/policy/written_premium_monthly.sql` |
| `insights_policy.written_premium_monthly` | `models/insights/policy/written_premium_monthly.sql` |
| `integration_claims.claim` | `models/integration/claims/claim.sql` |
| `integration_claims.claim_reserve_snapshot` | `models/integration/claims/claim_reserve_snapshot.sql` |
| `integration_claims.claim_transaction` | `models/integration/claims/claim_transaction.sql` |
| `integration_claims.sp_merge_claim` | `models/integration/claims/claim.sql` |
| `integration_claims.v_claim` | `models/integration/claims/claim.sql` |
| `integration_claims.v_claim_reserve_snapshot` | `models/integration/claims/claim_reserve_snapshot.sql` |
| `integration_claims.v_claim_transaction` | `models/integration/claims/claim_transaction.sql` |
| `integration_corporate.dim_cost_centre` | `models/integration/corporate/dim_cost_centre.sql` |
| `integration_corporate.dim_employee` | `models/integration/corporate/dim_employee.sql` |
| `integration_corporate.dim_org_unit` | `models/integration/corporate/dim_org_unit.sql` |
| `integration_corporate.v_dim_cost_centre` | `models/integration/corporate/dim_cost_centre.sql` |
| `integration_corporate.v_dim_employee` | `models/integration/corporate/dim_employee.sql` |
| `integration_corporate.v_dim_org_unit` | `models/integration/corporate/dim_org_unit.sql` |
| `integration_customer.customer_address` | `models/integration/customer/customer_address.sql` |
| `integration_customer.dim_broker` | `models/integration/customer/dim_broker.sql` |
| `integration_customer.dim_customer` | `models/integration/customer/dim_customer.sql` |
| `integration_customer.sp_load_dim_customer` | `snapshots/integration/customer/snap_dim_customer.sql + models/integration/customer/dim_customer.sql` |
| `integration_customer.v_customer_address` | `models/integration/customer/customer_address.sql` |
| `integration_customer.v_dim_broker` | `models/integration/customer/dim_broker.sql` |
| `integration_customer.v_dim_customer` | `models/integration/customer/dim_customer.sql` |
| `integration_finance.dim_gl_account` | `models/integration/finance/dim_gl_account.sql` |
| `integration_finance.gl_journal_line` | `models/integration/finance/gl_journal_line.sql` |
| `integration_finance.reinsurance_cession` | `models/integration/finance/reinsurance_cession.sql` |
| `integration_finance.sp_load_gl_journal_line` | `models/integration/finance/gl_journal_line.sql` |
| `integration_finance.v_dim_gl_account` | `models/integration/finance/dim_gl_account.sql` |
| `integration_finance.v_gl_journal_line` | `models/integration/finance/gl_journal_line.sql` |
| `integration_finance.v_reinsurance_cession` | `models/integration/finance/reinsurance_cession.sql` |
| `integration_legal_risk.fraud_alert` | `models/integration/legal_risk/fraud_alert.sql` |
| `integration_legal_risk.litigation_case` | `models/integration/legal_risk/litigation_case.sql` |
| `integration_legal_risk.regulatory_breach` | `models/integration/legal_risk/regulatory_breach.sql` |
| `integration_legal_risk.risk_register` | `models/integration/legal_risk/risk_register.sql` |
| `integration_legal_risk.sp_merge_fraud_alert` | `models/integration/legal_risk/fraud_alert.sql` |
| `integration_legal_risk.v_fraud_alert` | `models/integration/legal_risk/fraud_alert.sql` |
| `integration_legal_risk.v_litigation_case` | `models/integration/legal_risk/litigation_case.sql` |
| `integration_legal_risk.v_regulatory_breach` | `models/integration/legal_risk/regulatory_breach.sql` |
| `integration_legal_risk.v_risk_register` | `models/integration/legal_risk/risk_register.sql` |
| `integration_policy.dim_policy` | `models/integration/policy/dim_policy.sql` |
| `integration_policy.policy_coverage` | `models/integration/policy/policy_coverage.sql` |
| `integration_policy.premium_transaction` | `models/integration/policy/premium_transaction.sql` |
| `integration_policy.sp_load_dim_policy` | `snapshots/integration/policy/snap_dim_policy.sql + models/integration/policy/dim_policy.sql` |
| `integration_policy.sp_merge_premium_transaction` | `models/integration/policy/premium_transaction.sql` |
| `integration_policy.v_dim_policy` | `models/integration/policy/dim_policy.sql` |
| `integration_policy.v_policy_coverage` | `models/integration/policy/policy_coverage.sql` |
| `integration_policy.v_premium_transaction` | `models/integration/policy/premium_transaction.sql` |
| `loads/insights/claims/load_claims_loss_triangle.sql` | `models/insights/claims/claims_loss_triangle.sql` |
| `loads/insights/corporate/load_expense_by_cost_centre.sql` | `models/insights/corporate/expense_by_cost_centre.sql` |
| `loads/insights/corporate/load_headcount_by_unit.sql` | `models/insights/corporate/headcount_by_unit.sql` |
| `loads/insights/customer/load_broker_performance.sql` | `models/insights/customer/broker_performance.sql` |
| `loads/insights/finance/load_combined_ratio_quarterly.sql` | `models/insights/finance/combined_ratio_quarterly.sql` |
| `loads/insights/legal_risk/load_regulatory_risk_dashboard.sql` | `models/insights/legal_risk/regulatory_risk_dashboard.sql` |
| `loads/insights/policy/load_policy_inforce_snapshot.sql` | `models/insights/policy/policy_inforce_snapshot.sql` |
| `loads/insights/policy/load_written_premium_monthly.sql` | `models/insights/policy/written_premium_monthly.sql` |
| `loads/integration/claims/load_claim_reserve_snapshot.sql` | `models/integration/claims/claim_reserve_snapshot.sql` |
| `loads/integration/claims/load_claim_transaction.sql` | `models/integration/claims/claim_transaction.sql` |
| `loads/integration/corporate/load_dim_cost_centre.sql` | `models/integration/corporate/dim_cost_centre.sql` |
| `loads/integration/corporate/load_dim_employee.sql` | `models/integration/corporate/dim_employee.sql` |
| `loads/integration/corporate/load_dim_org_unit.sql` | `models/integration/corporate/dim_org_unit.sql` |
| `loads/integration/customer/load_customer_address.sql` | `models/integration/customer/customer_address.sql` |
| `loads/integration/customer/load_dim_broker.sql` | `models/integration/customer/dim_broker.sql` |
| `loads/integration/finance/load_dim_gl_account.sql` | `models/integration/finance/dim_gl_account.sql` |
| `loads/integration/finance/load_reinsurance_cession.sql` | `models/integration/finance/reinsurance_cession.sql` |
| `loads/integration/legal_risk/load_litigation_case.sql` | `models/integration/legal_risk/litigation_case.sql` |
| `loads/integration/legal_risk/load_regulatory_breach.sql` | `models/integration/legal_risk/regulatory_breach.sql` |
| `loads/integration/legal_risk/load_risk_register.sql` | `models/integration/legal_risk/risk_register.sql` |
| `loads/integration/policy/load_policy_coverage.sql` | `models/integration/policy/policy_coverage.sql` |
| `unload/claims/unload_claims_kpi_daily.sql` | `sql/exports/claims/export_claims_kpi_daily.sql` |
| `unload/customer/unload_customer_360.sql` | `sql/exports/customer/export_customer_360.sql` |
| `unload/finance/unload_combined_ratio_quarterly.sql` | `sql/exports/finance/export_combined_ratio_quarterly.sql` |
| `unload/finance/unload_loss_ratio_monthly.sql` | `sql/exports/finance/export_loss_ratio_monthly.sql` |
| `unload/legal_risk/unload_claims_fraud_exposure.sql` | `sql/exports/legal_risk/export_claims_fraud_exposure.sql` |
| `unload/legal_risk/unload_regulatory_risk_dashboard.sql` | `sql/exports/legal_risk/export_regulatory_risk_dashboard.sql` |
| `unload/policy/unload_written_premium_monthly.sql` | `sql/exports/policy/export_written_premium_monthly.sql` |
