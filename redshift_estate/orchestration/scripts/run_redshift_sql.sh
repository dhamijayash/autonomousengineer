#!/usr/bin/env bash
# Runs one INS_DWH SQL script (COPY / load / UNLOAD) for a Control-M job with audit logging.
#   run_redshift_sql.sh -j JOB_NAME -f relative/script.sql -d YYYYMMDD [-o schema.object]
# Placeholders ${BATCH_ID}, ${BUSINESS_DATE} and ${REDSHIFT_IAM_ROLE} are substituted before execution.
# DRY_RUN=1 prints the rendered SQL instead of executing it.
source "$(dirname "$0")/common.sh"

JOB="" FILE="" ODATE="" OBJECT=""
while getopts "j:f:d:o:" opt; do
    case "$opt" in
        j) JOB="$OPTARG" ;; f) FILE="$OPTARG" ;; d) ODATE="$OPTARG" ;; o) OBJECT="$OPTARG" ;;
        *) echo "usage: $0 -j JOB -f FILE -d YYYYMMDD [-o OBJECT]" >&2; exit 2 ;;
    esac
done
[[ -n "$JOB" && -n "$FILE" && -n "$ODATE" ]] || { echo "usage: $0 -j JOB -f FILE -d YYYYMMDD [-o OBJECT]" >&2; exit 2; }

BUSINESS_DATE="$(to_iso_date "$ODATE")"
SQL_FILE="${SQL_HOME}/${FILE}"
[[ -f "$SQL_FILE" ]] || { log "SQL file not found: $SQL_FILE"; exit 3; }
export BUSINESS_DATE REDSHIFT_IAM_ROLE="${REDSHIFT_IAM_ROLE:-arn:aws:iam::000000000000:role/insdwh-redshift-s3}"

BATCH_ID="$(current_batch_id "$BUSINESS_DATE")"
[[ -n "$BATCH_ID" ]] || { log "no RUNNING batch for $BUSINESS_DATE (did INS_DWH_OPEN_BATCH run?)"; exit 4; }
export BATCH_ID

"$(dirname "$0")/check_upstream.sh" "$JOB" "$BATCH_ID"

RENDERED="$(envsubst '${BATCH_ID} ${BUSINESS_DATE} ${REDSHIFT_IAM_ROLE}' < "$SQL_FILE")"
if [[ "$DRY_RUN" == "1" ]]; then
    printf -- '-- job=%s batch=%s business_date=%s object=%s\n%s\n' "$JOB" "$BATCH_ID" "$BUSINESS_DATE" "$OBJECT" "$RENDERED"
    exit 0
fi

mkdir -p "$LOG_DIR"
JOB_LOG="${LOG_DIR}/${JOB}_${ODATE}_$(date +%H%M%S).log"
RUN_ID="$(psql_scalar "CALL etl_control.sp_job_start(${BATCH_ID}, '$(sql_quote "$JOB")', '$(sql_quote "$OBJECT")', NULL);")"
log "job=$JOB run_id=$RUN_ID batch=$BATCH_ID file=$FILE"

set +e
psql -v ON_ERROR_STOP=1 -X --echo-errors <<<"$RENDERED" >"$JOB_LOG" 2>&1
RC=$?
set -e

ROWS="$({ grep -Eo '^(INSERT 0|DELETE|UPDATE|COPY) [0-9]+' "$JOB_LOG" || true; } | awk '{s+=$NF} END {print s+0}')"
if [[ $RC -eq 0 ]]; then
    psql_scalar "CALL etl_control.sp_job_end(${RUN_ID}, 'SUCCESS', ${ROWS}, NULL);" >/dev/null
    log "job=$JOB SUCCESS rows=$ROWS"
else
    ERR="$(grep -m1 -E 'ERROR' "$JOB_LOG" || echo "psql exit $RC")"
    psql_scalar "CALL etl_control.sp_job_end(${RUN_ID}, 'FAILED', ${ROWS}, '$(sql_quote "${ERR:0:4000}")');" >/dev/null || true
    log "job=$JOB FAILED rc=$RC: $ERR (log: $JOB_LOG)"
fi
exit $RC
