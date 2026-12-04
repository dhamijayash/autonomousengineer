#!/usr/bin/env bash
# Shared settings for INS_DWH batch scripts. Deployed to ${SCRIPT_HOME}/bin on the Control-M agent host.
# Connection uses standard libpq env vars (PGHOST, PGPORT, PGDATABASE, PGUSER) and ~/.pgpass for the password.
set -euo pipefail

SCRIPT_HOME="${SCRIPT_HOME:-/opt/insdwh}"
SQL_HOME="${SQL_HOME:-${SCRIPT_HOME}/sql}"                       # copy of redshift_estate/
DEPS_FILE="${DEPS_FILE:-${SQL_HOME}/orchestration/dependencies/upstream_jobs.tsv}"
LOG_DIR="${LOG_DIR:-${SCRIPT_HOME}/logs}"
export PGHOST="${PGHOST:-insdwh-prod.cluster-xxxx.ap-southeast-2.redshift.amazonaws.com}"
export PGPORT="${PGPORT:-5439}"
export PGDATABASE="${PGDATABASE:-insdwh}"
export PGUSER="${PGUSER:-dwhbatch}"
DRY_RUN="${DRY_RUN:-0}"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') [$(basename "$0")] $*" >&2; }

# Control-M passes %%$ODATE as YYYYMMDD; SQL expects YYYY-MM-DD.
to_iso_date() {
    local d="$1"
    if [[ "$d" =~ ^[0-9]{8}$ ]]; then echo "${d:0:4}-${d:4:2}-${d:6:2}"
    elif [[ "$d" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then echo "$d"
    else log "invalid date: $d"; return 2; fi
}

# Run a query and return a single scalar value.
psql_scalar() {
    if [[ "$DRY_RUN" == "1" ]]; then echo "${DRY_RUN_SCALAR:-0}"; return 0; fi
    psql -v ON_ERROR_STOP=1 -X -q -t -A -c "$1"
}

sql_quote() { printf "%s" "${1//\'/\'\'}"; }

current_batch_id() {
    psql_scalar "SELECT MAX(batch_id) FROM etl_control.batch_control WHERE business_date = '$1' AND batch_status = 'RUNNING';"
}
