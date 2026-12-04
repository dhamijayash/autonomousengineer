#!/usr/bin/env bash
# Defensive dependency check: verifies every upstream job of JOB_NAME succeeded in the current batch
# (etl_control.job_run_log), independent of Control-M conditions. Dependencies come from the generated
# orchestration/dependencies/upstream_jobs.tsv.
#   check_upstream.sh JOB_NAME BATCH_ID
source "$(dirname "$0")/common.sh"

JOB="${1:?job name required}"
BATCH_ID="${2:?batch id required}"

mapfile -t UPSTREAM < <(awk -F'\t' -v j="$JOB" '$1 == j && $2 !~ /_OPEN_BATCH$/ {print $2}' "$DEPS_FILE")
if [[ ${#UPSTREAM[@]} -eq 0 ]]; then
    log "job=$JOB has no upstream jobs"
    exit 0
fi

MISSING=()
for up in "${UPSTREAM[@]}"; do
    if [[ "$DRY_RUN" == "1" ]]; then continue; fi
    ok="$(psql_scalar "SELECT COUNT(*) FROM etl_control.job_run_log WHERE batch_id = ${BATCH_ID} AND job_name = '$(sql_quote "$up")' AND run_status = 'SUCCESS';")"
    [[ "$ok" -gt 0 ]] || MISSING+=("$up")
done

if [[ ${#MISSING[@]} -gt 0 ]]; then
    log "job=$JOB blocked; upstream not successful in batch $BATCH_ID: ${MISSING[*]}"
    exit 5
fi
log "job=$JOB upstream OK (${#UPSTREAM[@]}): ${UPSTREAM[*]}"
