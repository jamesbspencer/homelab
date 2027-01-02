#!/usr/bin/env bash
#
# homelab-backup.sh - Spencer's Homelab Automated Backup & Retention Pipeline
#
# Automates:
#   1. Transactional PostgreSQL dumps (globals + every non-template database except postgres)
#   2. Critical service state archives (Traefik TLS/config, OpenBao Raft data, Authentik media, Gitea config/repos, Paperless data/media, OtterWiki wikis, memd fetch policy, n8n workflow files)
#   3. Retention rotation (default: 7 daily snapshots + 4 Sunday weekly snapshots)
#   4. Optional NAS replication via rsync when BACKUP_NAS_DEST is configured
#   5. Push notification summary via ntfy
#
# Usage:
#   scripts/homelab-backup.sh [OPTIONS]
#
# Options:
#   --dry-run             Preview backup targets and retention without writing files
#   --no-notify           Skip sending push notification via ntfy
#   --keep-daily <N>      Number of daily backups to retain (default: 7)
#   --keep-weekly <N>     Number of weekly (Sunday) backups to retain (default: 4)
#   --topic <topic>       ntfy notification topic (default: backups)
#   -h, --help            Show this help message
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOMELAB_DIR="${HOMELAB_DIR:-/data/homelab}"

# Load optional BACKUP_* overrides from .env if present
if [ -f "${HOMELAB_DIR}/.env" ]; then
    while IFS='=' read -r key val; do
        case "$key" in
            BACKUP_NAS_DEST|BACKUP_ROOT|KEEP_DAILY|KEEP_WEEKLY|NTFY_TOPIC)
                val="${val%\"}"
                val="${val#\"}"
                val="${val%\'}"
                val="${val#\'}"
                [ -z "${!key:-}" ] && export "$key=$val"
                ;;
        esac
    done < <(grep -E '^BACKUP_|^KEEP_|^NTFY_TOPIC=' "${HOMELAB_DIR}/.env" 2>/dev/null || true)
fi

BACKUP_ROOT="${BACKUP_ROOT:-${HOMELAB_DIR}/backups}"
PG_CONTAINER="${PGVECTOR_CONTAINER:-pgvector}"
PG_USER="${PGVECTOR_USER:-postgres}"
KEEP_DAILY="${KEEP_DAILY:-7}"
KEEP_WEEKLY="${KEEP_WEEKLY:-4}"
NTFY_TOPIC="${NTFY_TOPIC:-backups}"
BACKUP_NAS_DEST="${BACKUP_NAS_DEST:-}"

DRY_RUN=false
DO_NOTIFY=true
START_TIME=$(date +%s)
DATE_STAMP=$(date '+%Y%m%d_%H%M%S')
DAY_OF_WEEK=$(date '+%u') # 7 = Sunday

NOTIFY_BIN=""
if [ -x "${SCRIPT_DIR}/notify.sh" ]; then
    NOTIFY_BIN="${SCRIPT_DIR}/notify.sh"
fi

while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run)     DRY_RUN=true; shift ;;
        --no-notify)   DO_NOTIFY=false; shift ;;
        --keep-daily)  KEEP_DAILY="$2"; shift 2 ;;
        --keep-weekly) KEEP_WEEKLY="$2"; shift 2 ;;
        --topic)       NTFY_TOPIC="$2"; shift 2 ;;
        -h|--help)     sed -ne 's/^# //p; /^set -euo/q' "$0"; exit 0 ;;
        *)             echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

notify() {
    local title="$1"
    local priority="$2"
    local tags="$3"
    local body="$4"
    if [ "$DO_NOTIFY" = true ] && [ -n "$NOTIFY_BIN" ]; then
        "$NOTIFY_BIN" -t "$title" -p "$priority" -g "$tags" "$NTFY_TOPIC" "$body" || \
            log "Warning: Failed to dispatch ntfy alert."
    fi
}

on_error() {
    local exit_code=$?
    log "Backup failed with exit code ${exit_code}."
    notify "Homelab Backup FAILED" 5 "rotating_light,backup" "Backup run ${DATE_STAMP} failed with exit code ${exit_code}. Check ${BACKUP_ROOT}/backup.log."
    exit "$exit_code"
}
trap on_error ERR

log "=================================================="
log "Starting Homelab Backup (${DATE_STAMP})"
log "Mode: $([ "$DRY_RUN" = true ] && echo 'DRY-RUN' || echo 'LIVE')"
log "Destination: ${BACKUP_ROOT}"
log "Retention: ${KEEP_DAILY} daily, ${KEEP_WEEKLY} weekly"
log "=================================================="

SNAPSHOT_DIR="${BACKUP_ROOT}/daily/${DATE_STAMP}"
DB_DIR="${SNAPSHOT_DIR}/postgres"
STATE_DIR="${SNAPSHOT_DIR}/state"

if [ "$DRY_RUN" = true ]; then
    log "[DRY-RUN] Would create ${SNAPSHOT_DIR}"
    log "[DRY-RUN] Would dump pgvector globals + every non-template database except postgres"
    log "[DRY-RUN] Would archive state: traefik, openbao, authentik, gitea, paperless, otterwiki, memd, n8n"
    [ -n "$BACKUP_NAS_DEST" ] && log "[DRY-RUN] Would rsync ${BACKUP_ROOT}/ -> ${BACKUP_NAS_DEST}"
    exit 0
fi

mkdir -p "$DB_DIR" "$STATE_DIR" "${BACKUP_ROOT}/weekly"
chmod 700 "$BACKUP_ROOT" "$SNAPSHOT_DIR"

# 1. PostgreSQL transactional dumps
log "Step 1: Dumping pgvector globals & databases..."
docker exec "$PG_CONTAINER" pg_dumpall -U "$PG_USER" --globals-only | gzip -9 > "${DB_DIR}/globals.sql.gz"

DBS=$(docker exec "$PG_CONTAINER" psql -U "$PG_USER" -t -A -c \
    "SELECT datname FROM pg_database WHERE datistemplate = false AND datname <> 'postgres' ORDER BY datname;")

DB_COUNT=0
for db in $DBS; do
    log "  - Dumping database: ${db}"
    docker exec "$PG_CONTAINER" pg_dump -U "$PG_USER" --no-owner --no-privileges "$db" | gzip -9 > "${DB_DIR}/${db}.sql.gz"
    DB_COUNT=$((DB_COUNT + 1))
done

# 2. Critical service state archives
log "Step 2: Archiving critical service state..."
archive_paths() {
    local name="$1"
    shift
    local existing=()
    for p in "$@"; do
        [ -e "${HOMELAB_DIR}/${p}" ] && existing+=("$p")
    done
    if [ "${#existing[@]}" -gt 0 ]; then
        log "  - Archiving ${name} (${existing[*]})"
        tar -C "$HOMELAB_DIR" -czf "${STATE_DIR}/${name}.tar.gz" --ignore-failed-read "${existing[@]}"
    fi
}

archive_paths "traefik"    "traefik/certs" "traefik/acme.json" "traefik/traefik.yml" "traefik/dynamic.yml"
archive_paths "openbao"    "openbao/config" "openbao/data"
archive_paths "authentik"  "authentik/media" "authentik/custom-templates"
archive_paths "gitea"      "gitea/gitea/conf" "gitea/git/repositories"
archive_paths "paperless"  "paperless/data" "paperless/media" "paperless/scripts"
archive_paths "otterwiki"  "otterwiki"
# memd/secrets/ is intentionally excluded (matching .env); store offline copies securely
archive_paths "memd"       "memd/fetch.yaml" "memd/docs" "memd/integrations"
# n8n/data/config can hold the encryption key, so only workflow files are archived
archive_paths "n8n"        "n8n/data/storage"
archive_paths "configs"    "docker-compose.yaml" "llama/presets.ini" "homepage/config"

# 3. Promote Sunday snapshots to weekly tier (hardlink copy to save space)
if [ "$DAY_OF_WEEK" = "7" ]; then
    log "Step 3: Promoting Sunday snapshot to weekly retention..."
    cp -al "$SNAPSHOT_DIR" "${BACKUP_ROOT}/weekly/${DATE_STAMP}"
fi

# 4. Retention rotation
log "Step 4: Enforcing retention (${KEEP_DAILY} daily, ${KEEP_WEEKLY} weekly)..."
find "${BACKUP_ROOT}/daily" -mindepth 1 -maxdepth 1 -type d | sort -r | tail -n +$((KEEP_DAILY + 1)) | xargs -r rm -rf
find "${BACKUP_ROOT}/weekly" -mindepth 1 -maxdepth 1 -type d | sort -r | tail -n +$((KEEP_WEEKLY + 1)) | xargs -r rm -rf

# 5. Optional NAS replication
NAS_STATUS="local only (set BACKUP_NAS_DEST to enable NAS sync)"
if [ -n "$BACKUP_NAS_DEST" ]; then
    log "Step 5: Replicating backups to ${BACKUP_NAS_DEST}..."
    mkdir -p "$BACKUP_NAS_DEST"
    rsync -rltD --delete --no-perms --no-owner --no-group --exclude='backup.log' "${BACKUP_ROOT}/" "${BACKUP_NAS_DEST}/"
    NAS_AVAIL=$(df -h "$BACKUP_NAS_DEST" 2>/dev/null | awk 'NR==2 {print $4}')
    NAS_STATUS="synced to ${BACKUP_NAS_DEST} (${NAS_AVAIL:-?} free)"
fi

SNAPSHOT_SIZE=$(du -sh "$SNAPSHOT_DIR" | awk '{print $1}')
TOTAL_SIZE=$(du -sh "$BACKUP_ROOT" | awk '{print $1}')
DURATION=$(( $(date +%s) - START_TIME ))

SUMMARY="Backup ${DATE_STAMP} completed in ${DURATION}s.
• Databases dumped: ${DB_COUNT} (+ globals)
• Snapshot size: ${SNAPSHOT_SIZE} (Total backups: ${TOTAL_SIZE})
• Replication: ${NAS_STATUS}"

log "=================================================="
log "$SUMMARY"
log "=================================================="

notify "Homelab Backup Complete" 3 "floppy_disk,white_check_mark" "$SUMMARY"
