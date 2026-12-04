#!/usr/bin/env bash
# Batch lifecycle used by Control-M control jobs.
#   batch_control.sh open       YYYYMMDD           -> INS_DWH_OPEN_BATCH
#   batch_control.sh checkpoint YYYYMMDD JOB_NAME  -> <SUB>_END_OF_DAY markers
#   batch_control.sh close      YYYYMMDD           -> INS_DWH_CLOSE_BATCH
source "$(dirname "$0")/common.sh"

ACTION="${1:?open|checkpoint|close}"
BUSINESS_DATE="$(to_iso_date "${2:?business date required}")"

case "$ACTION" in
    open)
        BATCH_ID="$(psql_scalar "CALL etl_control.sp_open_batch('${BUSINESS_DATE}', NULL);")"
        log "opened batch $BATCH_ID for $BUSINESS_DATE"
        ;;
    checkpoint)
        JOB="${3:?job name required}"
        BATCH_ID="$(current_batch_id "$BUSINESS_DATE")"
        "$(dirname "$0")/check_upstream.sh" "$JOB" "$BATCH_ID"
        RUN_ID="$(psql_scalar "CALL etl_control.sp_job_start(${BATCH_ID}, '$(sql_quote "$JOB")', NULL, NULL);")"
        psql_scalar "CALL etl_control.sp_job_end(${RUN_ID}, 'SUCCESS', 0, NULL);" >/dev/null
        log "checkpoint $JOB recorded for batch $BATCH_ID"
        ;;
    close)
        BATCH_ID="$(current_batch_id "$BUSINESS_DATE")"
        psql_scalar "CALL etl_control.sp_close_batch(${BATCH_ID}, 'COMPLETED');" >/dev/null
        STATUS="$(psql_scalar "SELECT batch_status FROM etl_control.batch_control WHERE batch_id = ${BATCH_ID};")"
        log "batch $BATCH_ID closed with status $STATUS"
        [[ "$STATUS" != "FAILED" ]]
        ;;
    *) echo "unknown action: $ACTION" >&2; exit 2 ;;
esac
