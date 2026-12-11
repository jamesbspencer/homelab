#!/usr/bin/env bash
#
# homelab-watchdog.sh - Proactive Disk, Container, OpenBao & Hardware Health Watchdog
#
# Monitors:
#   1. Host disk usage across /, /var, /var/log, /data (warn >= 80%, crit >= 90%)
#   2. Docker container states (exited, dead, restarting, unhealthy, OOMKilled)
#   3. OpenBao seal state (alerts if vault is sealed or unreachable)
#   4. brscan-skey open file descriptor count (guards against FD leak; warn >= 250)
#   5. NVIDIA GPU temperature (warn >= 85C)
#
# Stateful alerting:
#   Tracks active issues in STATE_FILE so each issue alerts once on onset,
#   repeats at most once every REMINDER_HOURS (default: 6h) if still unresolved,
#   and dispatches a recovery alert when all issues clear.
#
# Usage:
#   scripts/homelab-watchdog.sh [OPTIONS]
#
# Options:
#   --dry-run             Run checks and print findings without updating state or notifying
#   --no-notify           Run checks and update state without sending ntfy alerts
#   --status              Print current health summary and exit (no notification)
#   --topic <topic>       ntfy notification topic (default: alerts)
#   -h, --help            Show this help message
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NOTIFY_BIN="${SCRIPT_DIR}/notify.sh"
STATE_FILE="${WATCHDOG_STATE_FILE:-/tmp/homelab-watchdog.state}"
NTFY_TOPIC="${NTFY_TOPIC:-alerts}"

DISK_WARN="${DISK_WARN:-80}"
DISK_CRIT="${DISK_CRIT:-90}"
BRSCAN_FD_WARN="${BRSCAN_FD_WARN:-250}"
GPU_TEMP_WARN="${GPU_TEMP_WARN:-85}"
REMINDER_SEC="${REMINDER_SEC:-21600}" # 6 hours
MOUNTS="${WATCHDOG_MOUNTS:-/ /var /var/log /data}"

DRY_RUN=false
DO_NOTIFY=true
STATUS_ONLY=false

while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run)   DRY_RUN=true; shift ;;
        --no-notify) DO_NOTIFY=false; shift ;;
        --status)    STATUS_ONLY=true; DRY_RUN=true; DO_NOTIFY=false; shift ;;
        --topic)     NTFY_TOPIC="$2"; shift 2 ;;
        -h|--help)   sed -ne 's/^# //p; /^set -euo/q' "$0"; exit 0 ;;
        *)           echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

ISSUES=()
MAX_PRIORITY=3 # 3=default, 4=high (warn), 5=urgent (crit)

add_issue() {
    local severity="$1" # WARN or CRIT
    local msg="$2"
    ISSUES+=("[${severity}] ${msg}")
    if [ "$severity" = "CRIT" ]; then
        MAX_PRIORITY=5
    elif [ "$MAX_PRIORITY" -lt 4 ]; then
        MAX_PRIORITY=4
    fi
}

# 1. Host Disk Usage
for mnt in $MOUNTS; do
    if mountpoint -q "$mnt" 2>/dev/null || [ "$mnt" = "/" ]; then
        pct=$(df -P "$mnt" | awk 'NR==2 {gsub("%",""); print $5}')
        avail=$(df -hP "$mnt" | awk 'NR==2 {print $4}')
        if [ "$pct" -ge "$DISK_CRIT" ]; then
            add_issue "CRIT" "Disk ${mnt} at ${pct}% (${avail} free)"
        elif [ "$pct" -ge "$DISK_WARN" ]; then
            add_issue "WARN" "Disk ${mnt} at ${pct}% (${avail} free)"
        fi
    fi
done

# 2. Docker Container States
if command -v docker >/dev/null 2>&1; then
    while IFS='|' read -r name status health oom; do
        [ -z "$name" ] && continue
        cname="${name#/}"
        if [ "$status" != "running" ]; then
            add_issue "CRIT" "Container ${cname} is ${status}"
        elif [ "$health" = "unhealthy" ]; then
            add_issue "CRIT" "Container ${cname} is unhealthy"
        fi
        if [ "$oom" = "true" ]; then
            add_issue "WARN" "Container ${cname} was OOMKilled"
        fi
    done < <(docker inspect -f '{{.Name}}|{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}|{{.State.OOMKilled}}' $(docker ps -aq) 2>/dev/null || true)
else
    add_issue "CRIT" "Docker CLI unavailable"
fi

# 3. OpenBao Seal State
if docker ps --format '{{.Names}}' | grep -qx 'openbao'; then
    sealed=$(docker exec openbao bao status -format=json 2>/dev/null | python3 -c 'import sys,json; print(json.load(sys.stdin).get("sealed","unknown"))' 2>/dev/null || echo "unreachable")
    if [ "$sealed" != "False" ] && [ "$sealed" != "false" ]; then
        add_issue "CRIT" "OpenBao vault is sealed or unreachable (sealed=${sealed})"
    fi
fi

# 4. brscan-skey FD Leak Guard
if docker ps --format '{{.Names}}' | grep -qx 'brscan-skey'; then
    brscan_fds=$(docker exec brscan-skey sh -c 'for p in /proc/[0-9]*; do if [ "$(cat $p/comm 2>/dev/null)" = "brscan-skey-exe" ]; then ls "$p/fd" 2>/dev/null | wc -l; fi; done' 2>/dev/null | head -n 1 || echo "0")
    brscan_fds="${brscan_fds:-0}"
    if [ "$brscan_fds" -ge "$BRSCAN_FD_WARN" ]; then
        add_issue "WARN" "brscan-skey-exe has ${brscan_fds} open FDs (threshold ${BRSCAN_FD_WARN}); consider 'docker compose restart brscan-skey'"
    fi
fi

# 5. NVIDIA GPU Thermal Guard
if command -v nvidia-smi >/dev/null 2>&1; then
    gpu_temp=$(nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>/dev/null | head -n 1 | tr -d ' ' || echo "0")
    if [[ "$gpu_temp" =~ ^[0-9]+$ ]] && [ "$gpu_temp" -ge "$GPU_TEMP_WARN" ]; then
        add_issue "WARN" "NVIDIA GPU temperature at ${gpu_temp}C (threshold ${GPU_TEMP_WARN}C)"
    fi
fi

NOW=$(date +%s)
FINGERPRINT=$(printf '%s\n' "${ISSUES[@]}" | sort | sha256sum | awk '{print $1}')

if [ "$STATUS_ONLY" = true ]; then
    if [ "${#ISSUES[@]}" -eq 0 ]; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] OK: All homelab watchdog checks passed."
    else
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] ISSUES FOUND (${#ISSUES[@]}):"
        printf '  • %s\n' "${ISSUES[@]}"
    fi
    exit 0
fi

notify() {
    local title="$1"
    local priority="$2"
    local tags="$3"
    local body="$4"
    if [ "$DO_NOTIFY" = true ] && [ "$DRY_RUN" = false ] && [ -x "$NOTIFY_BIN" ]; then
        "$NOTIFY_BIN" -t "$title" -p "$priority" -g "$tags" "$NTFY_TOPIC" "$body" >/dev/null || \
            echo "[$(date '+%Y-%m-%d %H:%M:%S')] Warning: ntfy dispatch failed" >&2
    fi
}

PREV_FINGERPRINT=""
PREV_TIME=0
if [ -f "$STATE_FILE" ]; then
    PREV_FINGERPRINT=$(awk 'NR==1{print $1}' "$STATE_FILE" 2>/dev/null || true)
    PREV_TIME=$(awk 'NR==2{print $1}' "$STATE_FILE" 2>/dev/null || echo 0)
fi

if [ "${#ISSUES[@]}" -eq 0 ]; then
    # Healthy — send recovery alert if there was a previously active issue
    if [ -n "$PREV_FINGERPRINT" ]; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] RESOLVED: All watchdog checks back to healthy."
        notify "Homelab Watchdog: Resolved" 3 "white_check_mark,shield" "All previously reported disk, container, OpenBao, and hardware alerts have cleared."
        [ "$DRY_RUN" = false ] && rm -f "$STATE_FILE"
    fi
    exit 0
fi

# Issues detected
BODY=$(printf '• %s\n' "${ISSUES[@]}")
AGE=$(( NOW - PREV_TIME ))

if [ "$FINGERPRINT" != "$PREV_FINGERPRINT" ] || [ "$AGE" -ge "$REMINDER_SEC" ]; then
    TITLE="Homelab Watchdog Alert (${#ISSUES[@]} issue$([ "${#ISSUES[@]}" -gt 1 ] && echo 's'))"
    TAGS=$([ "$MAX_PRIORITY" -ge 5 ] && echo "rotating_light,warning" || echo "warning,wrench")
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ALERT (priority=${MAX_PRIORITY}):"
    echo "$BODY"
    notify "$TITLE" "$MAX_PRIORITY" "$TAGS" "$BODY"
    if [ "$DRY_RUN" = false ]; then
        printf '%s\n%s\n' "$FINGERPRINT" "$NOW" > "$STATE_FILE"
    fi
fi
